import 'package:app_24por7/src/model/estoque_repository.dart';
import 'dart:convert';
import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'OAuth redirect sends bearer only to backend and returns provider URL',
    () async {
      final client = ApiClient(
        baseUrl: 'https://api.example',
        httpClient: MockClient((request) async {
          expect(
            request.url.toString(),
            'https://api.example/mercado-pago/oauth',
          );
          expect(request.headers['Authorization'], 'Bearer admin-token');
          return http.Response(
            '',
            302,
            headers: {
              'location': 'https://auth.mercadopago.com/authorize?id=1',
            },
          );
        }),
      )..token = 'admin-token';

      final redirect = await client.authenticatedRedirect(
        '/mercado-pago/oauth',
      );

      expect(redirect.host, 'auth.mercadopago.com');
    },
  );

  test('401 clears current session and notifies the app', () async {
    var notified = false;
    final client =
        ApiClient(
            baseUrl: 'https://api.example',
            httpClient: MockClient(
              (_) async => http.Response('{"message":"expirou"}', 401),
            ),
          )
          ..token = 'expired-token'
          ..onUnauthorized = () => notified = true;

    await expectLater(client.get('/terminais'), throwsA(isA<ApiException>()));
    expect(client.token, isNull);
    expect(notified, isTrue);
  });

  test('401 com JWT já expirado também encerra a sessão', () async {
    String part(Map<String, Object> json) =>
        base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
    final expired =
        '${part({'alg': 'HS256'})}.${part({'exp': 1000})}.assinatura';
    var notified = false;
    final client =
        ApiClient(
            baseUrl: 'https://api.example',
            httpClient: MockClient(
              (_) async => http.Response('{"message":"expirou"}', 401),
            ),
          )
          ..token = expired
          ..onUnauthorized = () => notified = true;

    expect(client.isAuthenticated, isFalse);
    await expectLater(client.get('/terminais'), throwsA(isA<ApiException>()));
    expect(client.token, isNull);
    expect(notified, isTrue);
  });

  test(
    'login recusado (401 sem sessão) não dispara o aviso de sessão',
    () async {
      var notified = false;
      final client =
          ApiClient(
              baseUrl: 'https://api.example',
              httpClient: MockClient(
                (_) async =>
                    http.Response('{"message":"CPF ou senha inválidos"}', 401),
              ),
            )
            ..token = null
            ..onUnauthorized = () => notified = true;

      await expectLater(
        client.loginAdmin('1', 'x'),
        throwsA(isA<ApiException>()),
      );
      expect(notified, isFalse);
    },
  );

  test('errorMessage traduz erros da API e esconde os técnicos', () {
    expect(
      errorMessage(const ApiException('dup', 409, 'BARCODE_ALREADY_EXISTS')),
      'Código de barras já está associado a outro produto.',
    );
    expect(
      errorMessage(
        const ApiException('inválido', 400, 'VALIDATION_ERROR', {
          'nome': ['Informe o nome'],
        }),
      ),
      'Informe o nome',
    );
    expect(errorMessage(TypeError()), 'Algo deu errado. Tente de novo.');
  });

  test(
    'catálogo junta todas as páginas e produto único não baixa o catálogo',
    () async {
      Map<String, Object> produto(String id) => {
        'id': id,
        'codigoInterno': 'SKU-$id',
        'nome': 'Produto $id',
        'preco': '3.50',
        'unidadeMedida': 'UN',
        'categoria': 'BEBIDA',
      };
      final paths = <String>[];
      final client = ApiClient(
        baseUrl: 'https://api.example',
        httpClient: MockClient((request) async {
          paths.add('${request.url.path}?${request.url.query}');
          if (request.url.path == '/produtos/id') {
            return http.Response(jsonEncode(produto('p9')), 200);
          }
          final page = int.parse(request.url.queryParameters['page']!);
          return http.Response(
            jsonEncode({
              'content': [produto('p$page')],
              'number': page,
              'totalPages': 3,
              'totalElements': 3,
            }),
            200,
          );
        }),
      )..token = 'token';

      final unico = await EstoqueRepository(client: client).produto('p9');
      expect(unico?.id, 'p9');
      expect(paths, ['/produtos/id?id=p9']);

      final todos = await EstoqueRepository(client: client).listarProdutos();
      expect(todos.map((p) => p.id), ['p0', 'p1', 'p2']);
    },
  );
}
