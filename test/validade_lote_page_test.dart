import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/nota_fiscal_entrada.dart';
import 'package:app_24por7/src/model/nota_fiscal_entrada_repository.dart';
import 'package:app_24por7/src/page/validade_lote_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepository extends NotaFiscalEntradaRepository {
  _FakeRepository() : super(client: ApiClient());
  final pedidos = <(int, bool)>[];

  @override
  Future<List<ValidadeLote>> validades({
    int dias = 60,
    bool semEstoque = false,
  }) async {
    pedidos.add((dias, semEstoque));
    return [
      ValidadeLote.fromJson({
        'produtoId': 'p1',
        'produtoNome': 'BOMBOM RECHEADO 20G',
        'numeroLote': 'B0901',
        'dataValidade': '2026-11-01',
        'diasParaVencer': -13,
        'situacao': 'VENCIDO',
        'unidadeMedida': 'UN',
        'saldoCentral': 30,
        'quantidadeRecebida': 30,
        'notaNumero': '1238',
        'fornecedor': 'DISTRIBUIDORA EXEMPLO LTDA',
      }),
      ValidadeLote.fromJson({
        'produtoId': 'p2',
        'produtoNome': 'REFRIGERANTE COLA LATA 350ML',
        'numeroLote': 'R1102',
        'dataValidade': '2026-12-05',
        'diasParaVencer': 21,
        'situacao': 'VENCE_EM_BREVE',
        'unidadeMedida': 'UN',
        'saldoCentral': 24,
        'quantidadeRecebida': 24,
      }),
    ];
  }
}

void main() {
  testWidgets('lista os lotes por validade e troca o período', (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: ValidadeLotePage(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.pedidos.single, (60, false));
    expect(find.text('Vencido há 13 dias'), findsOneWidget);
    expect(find.text('Vence em 21 dias'), findsOneWidget);
    expect(find.text('1 lote vencido'), findsOneWidget);
    expect(
      find.textContaining('Lote B0901 · validade 01/11/2026'),
      findsOneWidget,
    );
    expect(
      find.textContaining('recebidos 30 UN · NF-e 1238 · DISTRIBUIDORA'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('validade-dias-365')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Incluir sem estoque'));
    await tester.pumpAndSettle();
    expect(repository.pedidos.last, (365, true));
  });

  test('lê os lotes do item da NF-e', () {
    final item = NotaFiscalItem.fromJson({
      'id': 'i1',
      'numeroItem': 1,
      'descricao': 'AGUA',
      'unidadeComercial': 'FD',
      'quantidade': 2,
      'valorTotal': 48,
      'acao': 'VINCULAR',
      'unidadeMedida': 'UN',
      'fatorConversao': 12,
      'quantidadeEntrada': 24,
      'custoUnitarioVenda': 2,
      'status': 'PRONTO',
      'lotes': [
        {
          'numeroLote': 'L2611B',
          'quantidade': 1,
          'quantidadeEntrada': 12,
          'dataFabricacao': '2026-07-20',
          'dataValidade': '2027-01-20',
        },
      ],
    });
    expect(item.lotes.single.numeroLote, 'L2611B');
    expect(item.lotes.single.quantidadeEntrada, 12);
    expect(item.lotes.single.dataValidade, DateTime(2027, 1, 20));
  });
}
