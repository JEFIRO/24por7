import 'dart:convert';
import 'dart:typed_data';

import 'package:app_24por7/core/theme/app_brand.dart';
import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/certificado_digital_repository.dart';
import 'package:app_24por7/src/model/empresa_branding.dart';
import 'package:app_24por7/src/page/certificado_digital_section.dart';
import 'package:app_24por7/src/page/configuracoes_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryStorage implements SessionStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async => this.value = value;
  @override
  Future<void> clear() async => value = null;
}

void main() {
  late List<http.Request> requests;
  late Map<String, dynamic> branding;
  late Map<String, dynamic> user;
  late Map<String, dynamic> certificado;

  ApiClient client() {
    requests = [];
    final api = ApiClient(
      baseUrl: 'http://api',
      sessionStorage: _MemoryStorage(),
      httpClient: MockClient((request) async {
        requests.add(request);
        final path = request.url.path;
        if (path == '/empresas/me/branding') {
          if (request.method == 'PUT') {
            branding = Map<String, dynamic>.from(jsonDecode(request.body));
          }
          return http.Response.bytes(
            utf8.encode(jsonEncode(branding)),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (path == '/empresas/me/branding/logo') {
          final escuro = request.url.queryParameters['variante'] == 'escuro';
          final key = escuro ? 'logoDarkUrl' : 'logoUrl';
          branding[key] = request.method == 'POST'
              ? 'https://bucket/o/empresas/e1/logo/novo.png'
              : null;
          return http.Response(jsonEncode(branding), 200);
        }
        if (path == '/empresas/me/certificado-digital') {
          if (request.method == 'DELETE') {
            certificado = {'cadastrado': false, 'servidorConfigurado': true};
          }
          return http.Response(jsonEncode(certificado), 200);
        }
        if (path == '/user/u1') {
          if (request.method == 'PUT') {
            user = {...user, ...jsonDecode(request.body) as Map};
            return http.Response('{"message":"ok"}', 200);
          }
          return http.Response(jsonEncode(user), 200);
        }
        return http.Response('{}', 404);
      }),
    );
    api.token = 'token';
    api.authenticatedUser = Map<String, dynamic>.from(user);
    return api;
  }

  setUp(() {
    resetBranding();
    certificado = {'cadastrado': false, 'servidorConfigurado': true};
    branding = {
      'nomeExibicao': 'Mercado Bom',
      'logoUrl': null,
      'logoDarkUrl': null,
      'corPrincipal': '#169DFF',
      'corSecundaria': '#62C8FF',
      'corDestaque': '#00D084',
    };
    user = {
      'userId': 'u1',
      'nome': 'Ana',
      'sobrenome': 'Silva',
      'email': 'ana@x.com',
      'cpf': '12345678900',
      'role': 'ADMIN',
    };
  });

  Future<ApiClient> pump(
    WidgetTester tester, {
    Future<PickedImage?> Function()? pickImage,
  }) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = client();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ConfiguracoesPage(
            brandingRepository: BrandingRepository(client: api),
            perfilRepository: PerfilRepository(client: api),
            pickImage:
                pickImage ??
                () async =>
                    (bytes: Uint8List.fromList([1, 2, 3]), name: 'logo.png'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('carrega e salva nome e logo da Empresa', (tester) async {
    await pump(tester);
    expect(find.text('Mercado Bom'), findsWidgets);

    await tester.enterText(find.byKey(const Key('branding-nome')), 'Bom Preço');
    await tester.enterText(
      find.byKey(const Key('branding-logo')),
      'https://cdn.exemplo.com/logo.png',
    );
    await tester.tap(find.byKey(const Key('branding-save')));
    await tester.pumpAndSettle();

    final put = requests.lastWhere((r) => r.method == 'PUT');
    final body = jsonDecode(put.body) as Map;
    expect(body['nomeExibicao'], 'Bom Preço');
    expect(body['logoUrl'], 'https://cdn.exemplo.com/logo.png');
    expect(brandingNotifier.value.displayName, 'Bom Preço');
    expect(brandingNotifier.value.logoUrl, 'https://cdn.exemplo.com/logo.png');
    // As cores do back voltam como vieram: o painel não as edita.
    expect(body['corPrincipal'], '#169DFF');
    expect(body['corSecundaria'], '#62C8FF');
    expect(body['corDestaque'], '#00D084');
  });

  testWidgets('envia o logo e mantém edições não salvas', (tester) async {
    await pump(tester);
    await tester.enterText(find.byKey(const Key('branding-nome')), 'Rascunho');
    await tester.tap(find.byKey(const Key('branding-upload')));
    await tester.pumpAndSettle();

    final post = requests.lastWhere((r) => r.method == 'POST');
    expect(post.url.path, '/empresas/me/branding/logo');
    expect(post.url.queryParameters['variante'], 'claro');
    expect(post.headers['content-type'], startsWith('multipart/form-data'));
    expect(
      brandingNotifier.value.logoUrl,
      'https://bucket/o/empresas/e1/logo/novo.png',
    );
    expect(find.text('https://bucket/o/empresas/e1/logo/novo.png'), findsOne);
    expect(find.text('Rascunho'), findsWidgets);

    await tester.tap(find.byKey(const Key('branding-remove')));
    await tester.pumpAndSettle();
    expect(requests.last.method, 'DELETE');
    expect(brandingNotifier.value.logoUrl, isNull);
  });

  testWidgets('recusa imagem acima de 5 MB sem enviar', (tester) async {
    await pump(
      tester,
      pickImage: () async =>
          (bytes: Uint8List(maxLogoBytes + 1), name: 'grande.png'),
    );
    await tester.tap(find.byKey(const Key('branding-upload')));
    await tester.pumpAndSettle();
    expect(find.text('A imagem deve ter no máximo 5 MB'), findsOneWidget);
    expect(requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('recusa logo sem https', (tester) async {
    await pump(tester);
    await tester.enterText(
      find.byKey(const Key('branding-logo')),
      'http://inseguro.com/logo.png',
    );
    await tester.tap(find.byKey(const Key('branding-save')));
    await tester.pumpAndSettle();
    expect(find.text('Use um link que comece com https://'), findsOneWidget);
    expect(requests.where((r) => r.method == 'PUT'), isEmpty);
  });

  testWidgets('salva o nome do admin e atualiza a sessão', (tester) async {
    final api = await pump(tester);
    await tester.enterText(find.byKey(const Key('perfil-nome')), 'Ana Maria');
    await tester.tap(find.byKey(const Key('perfil-save')));
    await tester.pumpAndSettle();

    final put = requests.lastWhere((r) => r.method == 'PUT');
    expect(put.url.path, '/user/u1');
    expect((jsonDecode(put.body) as Map)['nome'], 'Ana Maria');
    expect(api.authenticatedUser?['nome'], 'Ana Maria');
    expect(find.text('Perfil salvo'), findsOneWidget);
  });

  test('cores da Empresa não mudam o tema do painel', () {
    final config = EmpresaBranding.fromJson({
      'nomeExibicao': 'X',
      'corPrincipal': '#FF0000',
      'corSecundaria': '#00FF00',
      'corDestaque': '#0000FF',
    }).toConfig();
    expect(config.displayName, 'X');
    expect(AppTheme.light().colorScheme.primary, AppBrand.blue);
  });

  testWidgets('mostra o certificado A1 e envia o .pfx com a senha', (
    tester,
  ) async {
    final api = client();
    final enviados = <http.MultipartRequest>[];
    final multipartApi =
        ApiClient(
            baseUrl: 'http://api',
            sessionStorage: _MemoryStorage(),
            httpClient: _MultipartSpy(enviados, () => certificado),
          )
          ..token = 'token'
          ..authenticatedUser = api.authenticatedUser;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: CertificadoDigitalSection(
            repository: CertificadoDigitalRepository(client: multipartApi),
            pickFile: () async =>
                (bytes: Uint8List.fromList([1, 2, 3]), name: 'a1.pfx'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Nenhum certificado'), findsOneWidget);

    certificado = {
      'cadastrado': true,
      'servidorConfigurado': true,
      'titular': 'MUNDO SENAI LTDA:24700000000162',
      'cnpj': '24700000000162',
      'validoAte': '2030-01-01T00:00:00Z',
      'vencido': false,
    };
    await tester.tap(find.byKey(const Key('certificado-enviar')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('certificado-senha')), 's3nha');
    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();

    final post = enviados.single;
    expect(post.fields['senha'], 's3nha');
    expect(post.files.single.filename, 'a1.pfx');
    expect(find.textContaining('24.700.000/0001-62'), findsOneWidget);
    expect(find.text('Ativo'), findsOneWidget);
  });

  testWidgets('gerente vê o certificado, mas não envia', (tester) async {
    user['role'] = 'GERENTE';
    final api = client();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: CertificadoDigitalSection(
            repository: CertificadoDigitalRepository(client: api),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('certificado-enviar')), findsNothing);
    expect(find.textContaining('Só o administrador'), findsOneWidget);
  });
}

/// Cliente HTTP que guarda os envios multipart e devolve o certificado atual.
class _MultipartSpy extends http.BaseClient {
  _MultipartSpy(this.enviados, this.certificado);
  final List<http.MultipartRequest> enviados;
  final Map<String, dynamic> Function() certificado;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request is http.MultipartRequest) enviados.add(request);
    final body = request.method == 'GET' && enviados.isEmpty
        ? {'cadastrado': false, 'servidorConfigurado': true}
        : certificado();
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(body))),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}
