import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/core/widgets/app_form_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<String?> _abrir(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  String? resultado;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => resultado = await showAppForm<String>(
              context: context,
              builder: (context) => AppFormDialog(
                title: const Text('Contar'),
                content: const TextField(
                  decoration: InputDecoration(labelText: 'Quantidade'),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, 'ok'),
                    child: const Text('Salvar'),
                  ),
                ],
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return resultado;
}

void main() {
  testWidgets('no celular o formulário abre em folha inferior', (tester) async {
    await _abrir(tester, const Size(390, 844));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    // Ações em largura cheia, lado a lado, com 48 dp.
    final salvar = tester.getSize(find.widgetWithText(FilledButton, 'Salvar'));
    expect(salvar.width, greaterThan(150));
    expect(salvar.height, greaterThanOrEqualTo(48));
  });

  testWidgets('no desktop continua diálogo', (tester) async {
    await _abrir(tester, const Size(1280, 800));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('a folha sobe com o teclado', (tester) async {
    await _abrir(tester, const Size(390, 844));
    final antes = tester.getTopLeft(find.text('Salvar')).dy;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Salvar')).dy, lessThan(antes - 200));
  });
}
