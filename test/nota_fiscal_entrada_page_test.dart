import 'dart:typed_data';

import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/nota_fiscal_entrada.dart';
import 'package:app_24por7/src/model/nota_fiscal_entrada_repository.dart';
import 'package:app_24por7/src/page/nota_fiscal_entrada_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support_categorias.dart';

const _chave = '29261111222333000181550010000012341123456783';

Map<String, dynamic> _item(
  int n, {
  String status = 'PENDENTE',
  String acao = 'CRIAR',
  num? preco,
  String unidade = 'UN',
  num fator = 1,
}) => {
  'id': 'item-$n',
  'numeroItem': n,
  'descricao': 'PRODUTO $n',
  'unidadeComercial': unidade,
  'quantidade': 2,
  'valorTotal': 72,
  'acao': acao,
  'unidadeMedida': 'UN',
  'fatorConversao': fator,
  'embalagem': unidade != 'UN',
  'quantidadeEntrada': 2 * fator,
  'custoUnitarioVenda': 72 / (2 * fator),
  'status': status,
  'nomeProduto': 'PRODUTO $n',
  'precoVenda': preco,
  'categoria': 'Bebidas',
  'categoriaId': 'cat-bebidas',
  'mensagem': status == 'PENDENTE' ? 'Informe o preço de venda' : null,
};

NotaFiscalEntrada _nota({
  required List<Map<String, dynamic>> itens,
  String status = 'VALIDADA',
}) {
  final pendentes = itens.where((i) => i['status'] == 'PENDENTE').length;
  return NotaFiscalEntrada.fromJson({
    'id': 'nota-1',
    'chave': _chave,
    'numero': '1234',
    'serie': '1',
    'emitenteCnpj': '11222333000181',
    'emitenteNome': 'DISTRIBUIDORA EXEMPLO LTDA',
    'valorTotal': 72,
    'status': status,
    'totalPendentes': pendentes,
    'totalAvisos': 0,
    'podeConfirmar': status == 'VALIDADA' && pendentes == 0,
    'produtosCriados': status == 'CONCLUIDA' ? 1 : 0,
    'entradasLancadas': status == 'CONCLUIDA' ? 1 : 0,
    'itens': itens,
  });
}

class _FakeRepository extends NotaFiscalEntradaRepository {
  _FakeRepository({this.item}) : super(client: ApiClient());

  /// Item que a nota traz ao abrir; padrão: produto novo em CX.
  final Map<String, dynamic>? item;
  final ajustes = <Map<String, Object?>>[];
  var confirmou = false;

  @override
  Future<ChaveAcessoNfe> consultarChave(String chave) async =>
      ChaveAcessoNfe.fromJson({
        'chave': chave,
        'emitenteCnpj': '11222333000181',
        'serie': '1',
        'numero': '1234',
        'sefazDisponivel': false,
        'mensagem': 'Envie o XML desta NF-e para ver os itens',
        'notaId': 'nota-1',
        'status': 'VALIDADA',
      });

  @override
  Future<NotaFiscalEntrada> buscar(String id) async =>
      _nota(itens: [item ?? _item(1, unidade: 'CX')]);

  @override
  Future<NotaFiscalEntrada> enviarXml(Uint8List bytes, String fileName) =>
      buscar('nota-1');

  @override
  Future<NotaFiscalEntrada> ajustarItem(
    String notaId,
    String itemId, {
    String? acao,
    String? produtoId,
    String? nomeProduto,
    num? precoVenda,
    String? categoria,
    num? fatorConversao,
    bool usarMargem = false,
  }) async {
    ajustes.add({
      'preco': precoVenda,
      'fator': fatorConversao,
      'acao': acao,
      'categoria': categoria,
      'usarMargem': usarMargem,
    });
    return _nota(
      itens: [
        _item(
          1,
          status: 'PRONTO',
          preco: precoVenda,
          unidade: 'CX',
          fator: fatorConversao ?? 1,
        ),
      ],
    );
  }

  @override
  Future<NotaFiscalEntrada> confirmar(String id) async {
    confirmou = true;
    return _nota(
      status: 'CONCLUIDA',
      itens: [
        _item(1, status: 'IMPORTADO', preco: 5.5, unidade: 'CX', fator: 12),
      ],
    );
  }
}

void main() {
  setUpAll(usarCategoriasDeTeste);
  testWidgets('consulta a chave, ajusta o item e confirma a entrada', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: NotaFiscalEntradaPage(
          repository: repository,
          produtos: () async => const [],
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), _chave);
    await tester.tap(find.text('Consultar chave'));
    await tester.pumpAndSettle();
    expect(find.text('NF-e nº 1234 · série 1'), findsOneWidget);

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('DISTRIBUIDORA EXEMPLO LTDA'), findsOneWidget);
    expect(find.text('1 pendentes'), findsOneWidget);
    final confirmar = find.widgetWithText(
      FilledButton,
      'Confirmar entrada (1 itens)',
    );
    expect(tester.widget<FilledButton>(confirmar).onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('nfe-item-1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Preço de venda'),
      '5,50',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Unidades por CX'),
      '12',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('entram 24 UN no estoque'), findsOneWidget);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repository.ajustes.single['preco'], 5.5);
    expect(repository.ajustes.single['fator'], 12);
    expect(find.textContaining('2 CX × 12 = 24 UN'), findsOneWidget);

    await tester.tap(confirmar);
    await tester.pumpAndSettle();
    expect(repository.confirmou, isTrue);
    expect(
      find.textContaining('Entrada lançada no estoque central'),
      findsOneWidget,
    );
  });

  testWidgets('sem digitar preço, o item usa a margem da categoria', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: NotaFiscalEntradaPage(
          repository: repository,
          produtos: () async => const [],
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), _chave);
    await tester.tap(find.text('Consultar chave'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nfe-item-1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Unidades por CX'),
      '12',
    );
    await tester.pumpAndSettle();
    // Caixa de 36,00 com 12 latas: 3,00 por unidade + 30% de Bebidas.
    expect(find.textContaining('margem 30%'), findsOneWidget);
    expect(find.text('3,90'), findsOneWidget);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    final ajuste = repository.ajustes.single;
    expect(ajuste['usarMargem'], isTrue);
    expect(ajuste['preco'], isNull);
    expect(ajuste['categoria'], 'cat-bebidas');
  });

  testWidgets(
    'caixa vinculada: preço acompanha o fator, a regra e a troca de opção',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Como na nota gravada antes do fator: 36,00 + 30% = 46,80 por "unidade".
      final repository = _FakeRepository(
        item: {
          ..._item(1, status: 'AVISO', acao: 'VINCULAR', preco: 46.8),
          'unidadeComercial': 'CX',
          'embalagem': true,
          'produtoId': 'prod-1',
          'produtoNome': 'REFRIGERANTE',
          'precoAtual': 5.5,
          'precoAutomatico': true,
          'margemPercentual': 30,
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: NotaFiscalEntradaPage(
            repository: repository,
            produtos: () async => const [],
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), _chave);
      await tester.tap(find.text('Consultar chave'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nfe-item-1')));
      await tester.pumpAndSettle();

      String preco() => tester
          .widget<TextFormField>(find.byKey(const Key('nfe-item-preco')))
          .controller!
          .text;

      // Sem o fator, não sugere o preço da caixa inteira: fica o atual.
      expect(preco(), '5,50');
      expect(find.textContaining('informe as unidades por CX'), findsOneWidget);

      // 12 latas: 3,00 + 30% = 3,90, menor que 5,50 → mantém (não baixar).
      await tester.enterText(
        find.widgetWithText(TextField, 'Unidades por CX'),
        '12',
      );
      await tester.pumpAndSettle();
      expect(preco(), '5,50');
      expect(find.textContaining('não baixar'), findsOneWidget);

      // Trocar para "Criar produto" não apaga o preço: vem pela margem.
      await tester.tap(find.text('Criar produto'));
      await tester.pumpAndSettle();
      expect(preco(), '3,90');
      await tester.tap(find.text('Produto do catálogo'));
      await tester.pumpAndSettle();
      expect(preco(), '5,50');
    },
  );

  testWidgets('fator lembrado da última nota já calcula pela margem', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _FakeRepository(
      item: {
        ..._item(1, status: 'PRONTO', unidade: 'CX', fator: 12, preco: 3.9),
        'fatorConfirmado': true,
        'fatorLembrado': true,
        'precoAutomatico': true,
        'mensagem': 'Produto novo · 12 por CX, como na última nota',
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: NotaFiscalEntradaPage(
          repository: repository,
          produtos: () async => const [],
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), _chave);
    await tester.tap(find.text('Consultar chave'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nfe-item-1')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('como na última nota deste fornecedor'),
      findsOneWidget,
    );
    final preco = tester
        .widget<TextFormField>(find.byKey(const Key('nfe-item-preco')))
        .controller!
        .text;
    // 36,00 por caixa / 12 = 3,00 + 30% de Bebidas.
    expect(preco, '3,90');
  });

  testWidgets('falha no catálogo avisa e deixa tentar de novo', (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var tentativas = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: NotaFiscalEntradaPage(
          repository: _FakeRepository(),
          produtos: () async {
            if (++tentativas == 1) throw const ApiException('offline');
            return const [];
          },
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), _chave);
    await tester.tap(find.text('Consultar chave'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nfe-item-1')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Não foi possível carregar o catálogo'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'Preço de venda'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('nfe-item-1')));
    await tester.pumpAndSettle();
    expect(tentativas, 2);
    expect(
      find.textContaining('Não foi possível carregar o catálogo'),
      findsNothing,
    );
    expect(find.widgetWithText(TextField, 'Preço de venda'), findsOneWidget);
  });
}
