import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/promocao.dart';
import 'package:app_24por7/src/model/sugestao_produto.dart';
import 'package:app_24por7/src/model/sugestao_produto_repository.dart';
import 'package:app_24por7/src/page/sugestao_produto_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSugestaoRepository extends SugestaoProdutoRepository {
  _FakeSugestaoRepository(this.grupos) : super(client: ApiClient());
  List<SugestaoProdutoGrupo> grupos;
  final requests = <({String? condominioId, StatusSugestao? status})>[];
  final marked = <(String, StatusSugestao)>[];

  @override
  Future<List<SugestaoProdutoGrupo>> listar({
    String? condominioId,
    StatusSugestao? status,
  }) async {
    requests.add((condominioId: condominioId, status: status));
    return grupos
        .where((g) => status == null || g.status == status)
        .where((g) => condominioId == null || g.condominioId == condominioId)
        .toList();
  }

  @override
  Future<void> alterarStatus(
    SugestaoProdutoGrupo grupo,
    StatusSugestao status,
  ) async {
    marked.add((grupo.nomeNormalizado, status));
    grupos = [
      for (final g in grupos)
        g.nomeNormalizado == grupo.nomeNormalizado
            ? SugestaoProdutoGrupo.fromJson(_json(g.nome, g.moradores, status))
            : g,
    ];
  }

  @override
  Future<List<CondominioResumo>> condominios() async => const [
    CondominioResumo(id: 'c1', nome: 'Residencial Jardim', ativo: true),
  ];
}

Map<String, dynamic> _json(
  String nome,
  int moradores, [
  StatusSugestao status = StatusSugestao.pendente,
]) => {
  'condominioId': 'c1',
  'condominioNome': 'Residencial Jardim',
  'nomeNormalizado': nome.toLowerCase(),
  'nome': nome,
  'moradores': moradores,
  'ultimaSugestaoEm': '2026-11-10T15:00:00Z',
  'status': statusSugestaoToApi(status),
};

Future<void> _pump(WidgetTester tester, SugestaoProdutoRepository repo) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: SugestaoProdutoPage(repository: repo)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('converte o contrato do backend', () {
    final grupo = SugestaoProdutoGrupo.fromJson(
      _json('Leite sem lactose', 3, StatusSugestao.vouColocar),
    );
    expect(grupo.nomeNormalizado, 'leite sem lactose');
    expect(grupo.moradores, 3);
    expect(grupo.status, StatusSugestao.vouColocar);
    expect(statusSugestaoToApi(StatusSugestao.descartada), 'DESCARTADA');
  });

  testWidgets('abre nas pendentes com a contagem de moradores', (tester) async {
    final repo = _FakeSugestaoRepository([
      SugestaoProdutoGrupo.fromJson(_json('Leite sem lactose', 3)),
      SugestaoProdutoGrupo.fromJson(_json('Pão de queijo', 1)),
    ]);
    await _pump(tester, repo);

    expect(repo.requests.first.status, StatusSugestao.pendente);
    expect(find.text('Leite sem lactose'), findsOneWidget);
    expect(
      find.textContaining('3 moradores · Residencial Jardim'),
      findsOneWidget,
    );
    expect(
      find.textContaining('1 morador · Residencial Jardim'),
      findsOneWidget,
    );
  });

  testWidgets('marcar como vou colocar tira o item das pendentes', (
    tester,
  ) async {
    final repo = _FakeSugestaoRepository([
      SugestaoProdutoGrupo.fromJson(_json('Leite sem lactose', 3)),
    ]);
    await _pump(tester, repo);

    await tester.tap(find.byTooltip('Marcar sugestão'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vou colocar').last);
    await tester.pumpAndSettle();

    expect(repo.marked, [('leite sem lactose', StatusSugestao.vouColocar)]);
    expect(find.text('Nenhuma sugestão aqui'), findsOneWidget);
  });

  testWidgets('mostra estado vazio quando não há sugestões', (tester) async {
    await _pump(tester, _FakeSugestaoRepository([]));
    expect(find.text('Nenhuma sugestão aqui'), findsOneWidget);
  });
}
