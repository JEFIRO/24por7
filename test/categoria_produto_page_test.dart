import 'dart:convert';

import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/categoria_produto.dart';
import 'package:app_24por7/src/page/categoria_produto_page.dart';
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
  testWidgets('lista as categorias, cria com margem e muda a regra', (
    tester,
  ) async {
    CategoriaProdutoRepository.usarNosTestes(null);
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var naoReduzir = true;
    final categorias = <Map<String, dynamic>>[
      {
        'id': 'c1',
        'nome': 'Bebidas',
        'margemPercentual': 30,
        'ativo': true,
        'totalProdutos': 3,
      },
      {
        'id': 'c2',
        'nome': 'Doces',
        'margemPercentual': null,
        'ativo': true,
        'totalProdutos': 0,
      },
    ];
    final enviados = <Map<String, dynamic>>[];
    final api = ApiClient(
      baseUrl: 'http://api',
      sessionStorage: _MemoryStorage(),
      httpClient: MockClient((request) async {
        if (request.url.path == '/categorias-produto/regras') {
          naoReduzir = (jsonDecode(request.body) as Map)['naoReduzirPreco'];
        } else if (request.method == 'POST') {
          final body = Map<String, dynamic>.from(jsonDecode(request.body));
          enviados.add(body);
          final nova = {'id': 'c3', 'ativo': true, 'totalProdutos': 0, ...body};
          categorias.add(nova);
          return http.Response.bytes(utf8.encode(jsonEncode(nova)), 200);
        }
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'categorias': categorias,
              'naoReduzirPreco': naoReduzir,
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    )..token = 'token';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: CategoriaProdutoPage(
          repository: CategoriaProdutoRepository(client: api),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bebidas'), findsOneWidget);
    expect(find.text('+ 30%'), findsOneWidget);
    expect(find.text('Sem margem'), findsOneWidget);
    expect(find.text('3 produtos'), findsOneWidget);

    await tester.tap(find.byKey(const Key('categoria-nova')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('categoria-nome')), 'Salgados');
    await tester.enterText(find.byKey(const Key('categoria-margem')), '30');
    await tester.pumpAndSettle();
    expect(find.textContaining('R\$ 4,00 → venda R\$ 5,20'), findsOneWidget);
    await tester.tap(find.byKey(const Key('categoria-salvar')));
    await tester.pumpAndSettle();
    expect(enviados.single, {'nome': 'Salgados', 'margemPercentual': 30.0});
    expect(find.text('Salgados'), findsOneWidget);

    await tester.tap(find.byKey(const Key('categoria-nao-reduzir')));
    await tester.pumpAndSettle();
    expect(naoReduzir, isFalse);
  });
}
