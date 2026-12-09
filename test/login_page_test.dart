import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/page/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, LoginPage page) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: page,
      routes: {'/dashboard': (_) => const Text('Painel')},
    ),
  );
  await tester.pumpAndSettle();
}

bool _pediuParaSalvar(WidgetTester tester) => tester.testTextInput.log.any(
  (call) =>
      call.method == 'TextInput.finishAutofillContext' &&
      call.arguments == true,
);

void main() {
  testWidgets('CPF do login tem máscara e exige 11 dígitos', (tester) async {
    await _pump(tester, const LoginPage());

    final cpf = find.byKey(const Key('login-cpf'));
    String texto() => tester.widget<TextFormField>(cpf).controller!.text;

    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.text('Informe o CPF'), findsOneWidget);

    await tester.enterText(cpf, '123abc456');
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(texto(), '123.456');
    expect(find.text('O CPF tem 11 números'), findsOneWidget);

    await tester.enterText(cpf, '123456789019999');
    await tester.pump();
    expect(texto(), '123.456.789-01');
    expect(find.text('O CPF tem 11 números'), findsNothing);
  });

  testWidgets('CPF e senha ficam no mesmo grupo de preenchimento automático', (
    tester,
  ) async {
    await _pump(tester, const LoginPage());

    final grupo = find.byType(AutofillGroup);
    expect(grupo, findsOneWidget);
    List<String>? hints(Key key) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byKey(key),
            matching: find.byType(TextField),
          ),
        )
        .autofillHints
        ?.toList();
    for (final key in const [Key('login-cpf'), Key('login-senha')]) {
      expect(
        find.descendant(of: grupo, matching: find.byKey(key)),
        findsOneWidget,
      );
    }
    expect(hints(const Key('login-cpf')), [AutofillHints.username]);
    expect(hints(const Key('login-senha')), [AutofillHints.password]);
  });

  testWidgets('pede para salvar a senha só quando o login dá certo', (
    tester,
  ) async {
    var aceitar = false;
    final tentativas = <(String, String)>[];
    await _pump(
      tester,
      LoginPage(
        login: (cpf, senha) async {
          tentativas.add((cpf, senha));
          if (!aceitar) throw const ApiException('CPF ou senha inválidos', 401);
        },
      ),
    );

    await tester.enterText(find.byKey(const Key('login-cpf')), '52998224725');
    await tester.enterText(find.byKey(const Key('login-senha')), 'errada');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('CPF ou senha inválidos'), findsOneWidget);
    expect(_pediuParaSalvar(tester), isFalse);

    aceitar = true;
    await tester.enterText(find.byKey(const Key('login-senha')), 'certa');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(tentativas.last, ('52998224725', 'certa'));
    expect(_pediuParaSalvar(tester), isTrue);
    expect(find.text('Painel'), findsOneWidget);
  });
}
