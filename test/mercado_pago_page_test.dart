import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/mercado_pago_repository.dart';
import 'package:app_24por7/src/model/operational_repository.dart';
import 'package:app_24por7/src/page/condominio_terminal_page.dart';
import 'package:app_24por7/src/page/mercado_pago_page.dart';
import 'package:app_24por7/src/page/terminal_form_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Conta com duas Points: p1 no Terminal t1 e p2 livre.
class _FakeMercadoPago extends MercadoPagoRepository {
  _FakeMercadoPago() : super(client: ApiClient());
  bool vinculada = true;
  int desvinculacoesConta = 0;

  /// Point → Terminal interno.
  final Map<String, String?> vinculos = {'p1': 't1', 'p2': null};
  final List<String> chamadas = [];

  @override
  Future<MercadoPagoSetup> status() async => MercadoPagoSetup(
    contaVinculada: vinculada,
    maquininhaVinculada: vinculos.values.any((t) => t != null),
    configuracaoCompleta: false,
    quantidadeTerminais: 2,
    quantidadeMaquininhasVinculadas: vinculos.values
        .where((t) => t != null)
        .length,
  );

  @override
  Future<List<MercadoPagoPoint>> points() async => [
    for (final entry in vinculos.entries)
      MercadoPagoPoint(
        id: entry.key,
        posId: entry.key == 'p1' ? '111' : '222',
        vinculado: entry.value != null,
        terminalInternoId: entry.value,
      ),
  ];

  @override
  Future<void> desvincularConta() async {
    desvinculacoesConta++;
    vinculada = false;
    vinculos.updateAll((_, _) => null);
  }

  @override
  Future<void> vincular(String terminalId, String pointId) async {
    chamadas.add('vincular $terminalId $pointId');
    vinculos.updateAll((_, t) => t == terminalId ? null : t);
    vinculos[pointId] = terminalId;
  }

  @override
  Future<void> desvincular(String terminalId) async {
    chamadas.add('desvincular $terminalId');
    vinculos.updateAll((_, t) => t == terminalId ? null : t);
  }
}

class _FakeOperational extends OperationalRepository {
  _FakeOperational(this.mp) : super(client: ApiClient());
  final _FakeMercadoPago mp;

  String? _pointDe(String terminalId) {
    for (final entry in mp.vinculos.entries) {
      if (entry.value == terminalId) return entry.key;
    }
    return null;
  }

  TerminalAdmin _terminal(String id, String nome) => TerminalAdmin.fromJson({
    'id': id,
    'nome': nome,
    'condominioId': 'c1',
    'mercadoPagoTerminalId': _pointDe(id),
  });

  @override
  Future<List<CondominioAdmin>> condominios() async => [
    CondominioAdmin.fromJson({'idCondominio': 'c1', 'nome': 'Mundo Senai'}),
  ];

  @override
  Future<List<TerminalAdmin>> terminais({String? condominioId}) async => [
    _terminal('t1', 'Portaria'),
    _terminal('t2', 'Academia'),
  ];

  @override
  Future<TerminalAdmin> salvarTerminal({
    String? id,
    required String condominioId,
    required String nome,
    String? serialNumber,
    String? macAddress,
    String? ipAddress,
  }) async => TerminalAdmin.fromJson({
    'id': id ?? 't3',
    'nome': nome,
    'condominioId': condominioId,
  });
}

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: child),
);

void main() {
  group('Tela Mercado Pago', () {
    Future<_FakeMercadoPago> abrir(WidgetTester tester) async {
      final mp = _FakeMercadoPago();
      await tester.pumpWidget(
        _app(
          MercadoPagoPage(
            repository: mp,
            operationalRepository: _FakeOperational(mp),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return mp;
    }

    testWidgets('lista cada Terminal com a sua Point e as Points livres', (
      tester,
    ) async {
      await abrir(tester);
      expect(find.text('Portaria'), findsOneWidget);
      expect(find.text('Point 111'), findsOneWidget);
      expect(find.text('Academia'), findsOneWidget);
      expect(find.text('Points livres'), findsOneWidget);
      expect(find.text('Point 222'), findsOneWidget);
    });

    testWidgets('desvincula a conta após confirmar', (tester) async {
      final mp = await abrir(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Desvincular'));
      await tester.pumpAndSettle();
      expect(find.text('Desvincular conta Mercado Pago?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Desvincular'));
      await tester.pumpAndSettle();

      expect(mp.desvinculacoesConta, 1);
      expect(find.text('Conta Mercado Pago desvinculada.'), findsOneWidget);
      expect(find.text('Vincular conta'), findsOneWidget);
    });

    testWidgets('cancelar não desvincula a conta', (tester) async {
      final mp = await abrir(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Desvincular'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(mp.desvinculacoesConta, 0);
      expect(find.text('Conta Mercado Pago'), findsOneWidget);
    });

    testWidgets('vincula a Point livre ao Terminal sem Point', (tester) async {
      final mp = await abrir(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Vincular Point'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Academia'), findsWidgets);
      await tester.tap(find.widgetWithText(FilledButton, 'Vincular'));
      await tester.pumpAndSettle();

      expect(mp.chamadas, ['vincular t2 p2']);
      expect(find.text('Point vinculada.'), findsOneWidget);
      expect(find.text('Points livres'), findsNothing);
    });

    testWidgets('desvincula a Point de um Terminal', (tester) async {
      final mp = await abrir(tester);

      await tester.tap(find.byTooltip('Desvincular Point'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Portaria'), findsWidgets);
      await tester.tap(find.widgetWithText(FilledButton, 'Desvincular'));
      await tester.pumpAndSettle();

      expect(mp.chamadas, ['desvincular t1']);
      expect(find.text('Point desvinculada.'), findsOneWidget);
      expect(find.byTooltip('Desvincular Point'), findsNothing);
    });
  });

  group('Formulário de Terminal', () {
    Future<_FakeMercadoPago> abrir(
      WidgetTester tester, {
      TerminalAdmin? current,
    }) async {
      final mp = _FakeMercadoPago();
      final operational = _FakeOperational(mp);
      await tester.pumpWidget(
        _app(
          TerminalFormPage(
            repository: operational,
            condominios: await operational.condominios(),
            current: current,
            mercadoPago: mp,
            mercadoPagoResumo: await mp.resumo(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return mp;
    }

    testWidgets('mostra as Points livres e vincula ao salvar', (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final mp = await abrir(tester);

      expect(find.text('Maquininha Point'), findsOneWidget);
      expect(find.text('1 Point livre na conta.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome do Terminal'),
        'Salão',
      );
      await tester.tap(find.byKey(const Key('terminal-point')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Point 222').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();

      expect(mp.chamadas, ['vincular t3 p2']);
    });

    testWidgets('sem trocar a Point, não chama o Mercado Pago', (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final current = TerminalAdmin.fromJson({
        'id': 't1',
        'nome': 'Portaria',
        'condominioId': 'c1',
        'mercadoPagoTerminalId': 'p1',
      });
      final mp = await abrir(tester, current: current);

      expect(find.text('Point 111'), findsOneWidget);
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();

      expect(mp.chamadas, isEmpty);
    });
  });

  group('Lista de Condomínios e Terminais', () {
    testWidgets('mostra a Point de cada Terminal e permite vincular', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final mp = _FakeMercadoPago();
      await tester.pumpWidget(
        _app(
          CondominioTerminalPage(
            repository: _FakeOperational(mp),
            mercadoPagoRepository: mp,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Point 111'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Vincular Point'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Vincular'));
      await tester.pumpAndSettle();

      expect(mp.chamadas, ['vincular t2 p2']);
      expect(find.text('Point 222'), findsOneWidget);
    });
  });
}
