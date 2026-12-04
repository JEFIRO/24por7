import 'package:app_24por7/core/formatters/app_validators.dart';
import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/produto.dart';
import 'package:app_24por7/src/page/produto_select_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TalkBack lê o seletor como botão, com valor e erro', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final form = GlobalKey<FormState>();
    final produtos = [
      Produto.fromJson({
        'id': 'p1',
        'codigoInterno': 'SKU1',
        'nome': 'Água 500ml',
        'preco': '3.50',
      }),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Form(
            key: form,
            child: ProdutoSelectField(
              produtos: produtos,
              validator: AppValidators.selecionado('Escolha o produto'),
            ),
          ),
        ),
      ),
    );

    final campo = find.bySemanticsLabel('Produto');
    expect(
      tester.getSemantics(campo),
      isSemantics(
        label: 'Produto',
        value: 'nenhum produto escolhido',
        hint: 'Abre a busca de produto',
        isButton: true,
        hasTapAction: true,
      ),
    );

    form.currentState!.validate();
    await tester.pump();
    expect(
      tester.getSemantics(campo).value,
      'nenhum produto escolhido. Erro: Escolha o produto',
    );

    await tester.tap(campo);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Água 500ml'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(campo).value, 'Água 500ml');
    semantics.dispose();
  });
}
