import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:qr_flutter/qr_flutter.dart';

import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/link_entrada.dart';
import 'package:app_24por7/src/page/link_entrada_cartaz.dart';
import 'package:app_24por7/src/page/link_entrada_page.dart';

/// Corpo em UTF-8, como o backend responde (o ApiClient decodifica assim).
http.Response _json(Object? body, int status) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

Map<String, Object?> _condominio(String id, String nome, {bool ativo = true}) =>
    {'idCondominio': id, 'nome': nome, 'ativo': ativo};

Map<String, Object?> _link(
  String id,
  String nome, {
  String codigo = 'K7M2QX9P4HTR',
  bool comUrl = true,
}) => {
  'condominioId': id,
  'condominioNome': nome,
  'codigo': codigo,
  'url': comUrl ? 'https://app.dominio.com/entrar/$codigo' : null,
  'geradoEm': '2026-12-04T15:00:00Z',
};

void main() {
  late List<String> calls;
  late List<Map<String, Object?>> condominios;
  late Map<String, http.Response Function()> respostas;

  setUpAll(() async {
    tz.initializeTimeZones();
    await initializeDateFormatting('pt_BR');
  });

  setUp(() {
    calls = [];
    condominios = [_condominio('c1', 'Residencial Jardins')];
    respostas = {};
    FlutterSecureStorage.setMockInitialValues({});
  });

  Widget page({String? condominioId}) {
    final client = MockClient((request) async {
      final call = '${request.method} ${request.url.path}';
      calls.add(call);
      if (respostas.containsKey(call)) return respostas[call]!();
      if (request.url.path == '/condominios') {
        return http.Response(jsonEncode(condominios), 200);
      }
      final match = RegExp(
        r'/admin/app-cliente/condominios/(\w+)/link-entrada(/regenerar)?$',
      ).firstMatch(request.url.path);
      if (match != null) {
        final id = match.group(1)!;
        final nome =
            condominios.firstWhere((c) => c['idCondominio'] == id)['nome']!
                as String;
        return http.Response(
          jsonEncode(
            _link(
              id,
              nome,
              codigo: match.group(2) == null ? 'K7M2QX9P4HTR' : 'ABCD2345EFGH',
            ),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 404);
    });
    final api = ApiClient(httpClient: client, baseUrl: 'http://api')
      ..token = 'test';
    return MaterialApp(
      home: Scaffold(
        body: LinkEntradaPage(
          repository: LinkEntradaRepository(client: api),
          condominioId: condominioId,
          gerarCartaz: ({required link, nomeLoja}) async => Uint8List(0),
        ),
      ),
    );
  }

  Future<void> abrir(WidgetTester tester, {String? condominioId}) async {
    tester.view
      ..physicalSize = const Size(1200, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(page(condominioId: condominioId));
    await tester.pumpAndSettle();
  }

  test('formata o código em blocos de 4', () {
    expect(formatarCodigoEntrada('k7m2qx9p4htr'), 'K7M2-QX9P-4HTR');
    expect(formatarCodigoEntrada('K7M2-QX9P 4HTR'), 'K7M2-QX9P-4HTR');
  });

  test('mensagem de compartilhar segue a especificação', () {
    final link = LinkEntrada.fromJson(_link('c1', 'Residencial Jardins'));
    expect(
      link.mensagemCompartilhar,
      'Agora o Residencial Jardins tem o App 24/7! Toque no link para entrar: '
      'https://app.dominio.com/entrar/K7M2QX9P4HTR\n'
      'Se pedir, o código é K7M2-QX9P-4HTR.',
    );
    expect(link.urlCurta, 'app.dominio.com/entrar/K7M2QX9P4HTR');
    expect(link.dominio, 'app.dominio.com');
  });

  test('gera o cartaz em PDF', () async {
    final bytes = await gerarCartazLinkEntrada(
      link: LinkEntrada.fromJson(_link('c1', 'Residencial Jardins')),
      nomeLoja: 'Mercado Bom Preço',
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  testWidgets('com um só condomínio abre direto, sem seletor', (tester) async {
    await abrir(tester);

    expect(find.byKey(const Key('link-entrada-condominio')), findsNothing);
    expect(find.text('K7M2-QX9P-4HTR'), findsOneWidget);
    expect(find.text('app.dominio.com/entrar/K7M2QX9P4HTR'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('Gerado em 04/12/2026 12:00'), findsOneWidget);
    expect(calls, [
      'GET /condominios',
      'GET /admin/app-cliente/condominios/c1/link-entrada',
    ]);
  });

  testWidgets('copiar código mostra "Copiado"', (tester) async {
    String? copiado;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiado = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await abrir(tester);
    await tester.tap(find.byKey(const Key('link-entrada-copiar-codigo')));
    await tester.pump();
    expect(find.text('Copiado'), findsOneWidget);
    expect(copiado, 'K7M2-QX9P-4HTR');
  });

  testWidgets('sem url esconde QR, link, compartilhar e imprimir', (
    tester,
  ) async {
    respostas['GET /admin/app-cliente/condominios/c1/link-entrada'] = () =>
        http.Response(
          jsonEncode(_link('c1', 'Residencial Jardins', comUrl: false)),
          200,
        );
    await abrir(tester);

    expect(find.byKey(const Key('link-entrada-sem-url')), findsOneWidget);
    expect(find.text('K7M2-QX9P-4HTR'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
    expect(find.byKey(const Key('link-entrada-copiar-link')), findsNothing);
    expect(find.byKey(const Key('link-entrada-compartilhar')), findsNothing);
    expect(find.byKey(const Key('link-entrada-imprimir')), findsNothing);
  });

  testWidgets('com vários condomínios mostra o seletor e troca o link', (
    tester,
  ) async {
    condominios = [
      _condominio('c1', 'Residencial Jardins'),
      _condominio('c2', 'Vila Nova'),
      _condominio('c3', 'Desativado', ativo: false),
    ];
    await abrir(tester, condominioId: 'c2');

    expect(find.byKey(const Key('link-entrada-condominio')), findsOneWidget);
    expect(find.text('Vila Nova'), findsWidgets);
    expect(calls.last, 'GET /admin/app-cliente/condominios/c2/link-entrada');

    await tester.tap(find.byKey(const Key('link-entrada-condominio')));
    await tester.pumpAndSettle();
    expect(find.text('Desativado'), findsNothing);
    await tester.tap(find.text('Residencial Jardins').last);
    await tester.pumpAndSettle();
    expect(calls.last, 'GET /admin/app-cliente/condominios/c1/link-entrada');
  });

  testWidgets('gerar novo link pede confirmação e atualiza a tela', (
    tester,
  ) async {
    await abrir(tester);

    await tester.tap(find.byKey(const Key('link-entrada-regenerar')));
    await tester.pumpAndSettle();
    expect(find.text('Gerar um novo link?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('POST')), isEmpty);

    await tester.tap(find.byKey(const Key('link-entrada-regenerar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('link-entrada-confirmar-regenerar')));
    await tester.pumpAndSettle();

    expect(
      calls.last,
      'POST /admin/app-cliente/condominios/c1/link-entrada/regenerar',
    );
    expect(find.text('ABCD-2345-EFGH'), findsOneWidget);
    expect(
      find.text('Novo link gerado. Imprima o cartaz de novo.'),
      findsOneWidget,
    );
  });

  testWidgets('conflito concorrente repete o GET uma vez sem avisar', (
    tester,
  ) async {
    var tentativas = 0;
    respostas['GET /admin/app-cliente/condominios/c1/link-entrada'] = () {
      tentativas++;
      return tentativas == 1
          ? http.Response(
              jsonEncode({
                'status': 'CONFLICT',
                'message': 'conflito',
                'code': 'CONDOMINIO_LINK_CONCURRENT',
              }),
              409,
            )
          : http.Response(jsonEncode(_link('c1', 'Residencial Jardins')), 200);
    };
    await abrir(tester);

    expect(tentativas, 2);
    expect(find.text('K7M2-QX9P-4HTR'), findsOneWidget);
  });

  testWidgets('condomínio desativado volta ao seletor com aviso', (
    tester,
  ) async {
    condominios = [
      _condominio('c1', 'Residencial Jardins'),
      _condominio('c2', 'Vila Nova'),
    ];
    respostas['GET /admin/app-cliente/condominios/c1/link-entrada'] = () =>
        _json({
          'status': 'NOT_FOUND',
          'message': 'Condomínio não encontrado',
          'code': 'CONDOMINIUM_NOT_FOUND',
        }, 404);
    await abrir(tester);

    expect(
      find.text('Condomínio não encontrado ou desativado.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('link-entrada-condominio')), findsOneWidget);
    expect(find.text('Escolha o condomínio'), findsOneWidget);
  });
}
