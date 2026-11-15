import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/recuperacao_senha_repository.dart';
import 'package:app_24por7/src/page/login_page.dart';
import 'package:app_24por7/src/page/recuperar_senha_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepository extends RecuperacaoSenhaRepository {
  _FakeRepository() : super(client: ApiClient());
  final chamadas = <String>[];
  bool codigoValido = true;

  @override
  Future<void> solicitar(String cpf) async => chamadas.add('solicitar $cpf');

  @override
  Future<String> validarCodigo(String cpf, String codigo) async {
    chamadas.add('validar $cpf $codigo');
    if (!codigoValido) {
      throw const ApiException('x', 400, 'PASSWORD_RESET_INVALID');
    }
    return 'tok';
  }

  @override
  Future<void> redefinir({
    required String cpf,
    required String token,
    required String novaSenha,
  }) async => chamadas.add('redefinir $cpf $token $novaSenha');
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: home));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('login mostra e esconde a senha', (tester) async {
    await _pump(tester, const LoginPage());
    EditableText campo() => tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('login-senha')),
        matching: find.byType(EditableText),
      ),
    );

    expect(campo().obscureText, isTrue);
    await tester.tap(find.byTooltip('Mostrar senha'));
    await tester.pump();
    expect(campo().obscureText, isFalse);
    await tester.tap(find.byTooltip('Esconder senha'));
    await tester.pump();
    expect(campo().obscureText, isTrue);
  });

  testWidgets('login abre a recuperação levando o CPF digitado', (
    tester,
  ) async {
    await _pump(tester, const LoginPage());
    await tester.enterText(find.byType(TextFormField).first, '12345678901');
    await tester.tap(find.byKey(const Key('login-esqueci-senha')));
    await tester.pumpAndSettle();

    expect(find.byType(RecuperarSenhaPage), findsOneWidget);
    expect(find.text('Recuperar senha'), findsOneWidget);
  });

  testWidgets('recupera a senha em três etapas e volta com o CPF', (
    tester,
  ) async {
    final repo = _FakeRepository();
    String? devolvido;
    await _pump(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async =>
                devolvido = await Navigator.of(context).push<String>(
                  MaterialPageRoute(
                    builder: (_) => RecuperarSenhaPage(repository: repo),
                  ),
                ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('recuperar-acao')));
    await tester.pump();
    expect(find.text('Informe os 11 dígitos do CPF'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('recuperar-cpf')),
      '12345678901',
    );
    await tester.tap(find.byKey(const Key('recuperar-acao')));
    await tester.pumpAndSettle();
    expect(find.text('Confira seu e-mail'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('recuperar-codigo')), '123456');
    await tester.tap(find.byKey(const Key('recuperar-acao')));
    await tester.pumpAndSettle();
    expect(find.text('Crie uma nova senha'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('recuperar-senha')),
      'nova1234',
    );
    await tester.enterText(
      find.byKey(const Key('recuperar-confirmacao')),
      'outra123',
    );
    await tester.tap(find.byKey(const Key('recuperar-acao')));
    await tester.pump();
    expect(find.text('As senhas não conferem'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('recuperar-confirmacao')),
      'nova1234',
    );
    await tester.tap(find.byKey(const Key('recuperar-acao')));
    await tester.pumpAndSettle();

    expect(repo.chamadas, [
      'solicitar 12345678901',
      'validar 12345678901 123456',
      'redefinir 12345678901 tok nova1234',
    ]);
    expect(find.byType(RecuperarSenhaPage), findsNothing);
    expect(devolvido, '123.456.789-01');
  });

  testWidgets('código inválido mostra mensagem amigável', (tester) async {
    final repo = _FakeRepository()..codigoValido = false;
    await _pump(
      tester,
      RecuperarSenhaPage(cpfInicial: '12345678901', repository: repo),
    );
    await tester.tap(find.byKey(const Key('recuperar-acao')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recuperar-codigo')), '000000');
    await tester.tap(find.byKey(const Key('recuperar-acao')));
    await tester.pumpAndSettle();

    expect(
      find.text('Código inválido ou expirado. Peça um novo código.'),
      findsOneWidget,
    );
    expect(find.text('Confira seu e-mail'), findsOneWidget);
  });
}
