import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/cnpj_service.dart';
import 'package:app_24por7/src/model/operational_repository.dart';
import 'package:app_24por7/src/page/onboarding_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support_cep.dart';
import 'support_cnpj.dart';

class _FakeRepository extends OperationalRepository {
  Map<String, dynamic>? sent;

  @override
  Future<Map<String, dynamic>> onboarding(Map<String, dynamic> payload) async {
    sent = payload;
    return {'empresaId': 'e1'};
  }
}

void main() {
  late _FakeRepository repository;
  late FakeCepService cep;
  late FakeCnpjService cnpj;
  final logins = <(String, String)>[];

  Future<void> pump(
    WidgetTester tester, {
    bool cepFalha = false,
    FakeCnpjService? cnpjService,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repository = _FakeRepository();
    cep = FakeCepService(falhar: cepFalha);
    cnpj = cnpjService ?? FakeCnpjService();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: OnboardingPage(
          repository: repository,
          login: (cpf, senha) async => logins.add((cpf, senha)),
          cepService: cep,
          cnpjService: cnpj,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester, Map<String, String> values) async {
    for (final entry in values.entries) {
      final field = find.byKey(Key('onboarding-${entry.key}'));
      await tester.ensureVisible(field);
      await tester.enterText(field, entry.value);
    }
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
  }

  TextField campo(WidgetTester tester, String key) => tester.widget<TextField>(
    find.descendant(
      of: find.byKey(Key('onboarding-$key')),
      matching: find.byType(TextField),
    ),
  );

  const voce = {
    'gestorNome': 'Ana',
    'gestorSobrenome': 'Silva',
    'gestorCpf': '52998224725',
    'gestorNascimento': '05031990',
    'gestorEmail': 'ana@x.com',
    'gestorSenha': 'segredo123',
    'gestorSenhaConfirmacao': 'segredo123',
  };

  testWidgets('primeira etapa reúne os dados do gestor e valida tudo junto', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Sobre você'), findsOneWidget);
    expect(find.text('Você'), findsOneWidget);
    expect(find.text('Revisão'), findsOneWidget);

    await next(tester);
    expect(find.text('Sobre você'), findsOneWidget);
    expect(find.text('Preencha este campo'), findsWidgets);

    await fill(tester, {
      ...voce,
      'gestorCpf': '1234567',
      'gestorNascimento': '31022000',
    });
    await next(tester);
    expect(find.text('O CPF tem 11 números'), findsOneWidget);
    expect(find.text('Digite uma data válida'), findsOneWidget);

    await fill(tester, {'gestorCpf': '11111111111'});
    await next(tester);
    expect(find.text('CPF inválido. Confira os números'), findsOneWidget);
    expect(find.text('Sobre você'), findsOneWidget);
  });

  testWidgets('CPF e senha ficam no mesmo grupo e pedem para salvar', (
    tester,
  ) async {
    bool pediuParaSalvar() => tester.testTextInput.log.any(
      (call) =>
          call.method == 'TextInput.finishAutofillContext' &&
          call.arguments == true,
    );
    await pump(tester);
    expect(find.byType(AutofillGroup), findsOneWidget);
    expect(campo(tester, 'gestorCpf').autofillHints, [AutofillHints.username]);
    expect(campo(tester, 'gestorSenha').autofillHints, [
      AutofillHints.newPassword,
    ]);

    // Senha inválida não pede para salvar.
    await fill(tester, {...voce, 'gestorSenha': '123'});
    await next(tester);
    expect(pediuParaSalvar(), isFalse);

    await fill(tester, {'gestorSenha': 'segredo123'});
    await next(tester);
    expect(find.text('Sua empresa'), findsOneWidget);
    expect(pediuParaSalvar(), isTrue);
  });

  testWidgets('a senha precisa ser confirmada igual', (tester) async {
    await pump(tester);
    await fill(tester, {...voce, 'gestorSenhaConfirmacao': ''});
    await next(tester);
    expect(find.text('Repita a senha'), findsOneWidget);

    await fill(tester, {'gestorSenhaConfirmacao': 'segredo124'});
    await next(tester);
    expect(find.text('As senhas não são iguais'), findsOneWidget);
    expect(find.text('Sobre você'), findsOneWidget);

    await fill(tester, {'gestorSenhaConfirmacao': 'segredo123'});
    await next(tester);
    expect(find.text('Sua empresa'), findsOneWidget);
  });

  testWidgets('CNPJ só com zeros é aceito para testes, sem ir à Receita', (
    tester,
  ) async {
    await pump(tester);
    await fill(tester, voce);
    await next(tester);
    await fill(tester, {'empresaCnpj': '00000000000000'});
    expect(cnpj.consultas, isEmpty);
    expect(
      find.text('CNPJ de teste. Preencha os dados abaixo.'),
      findsOneWidget,
    );
    await fill(tester, {
      'razaoSocial': 'Mercado Teste LTDA',
      'nomeFantasia': 'Mercado Teste',
      'empresaEmail': 'teste@x.com',
      'empresaTelefone': '11999998888',
      'cep': '01310100',
      'numero': '10',
    });
    await next(tester);
    expect(find.text('Tudo certo?'), findsOneWidget);
    await next(tester);
    expect(repository.sent!['empresa']['cnpj'], '00000000000000');
  });

  testWidgets('CNPJ traz os dados da Receita e o cadastro é enviado', (
    tester,
  ) async {
    await pump(tester);
    await fill(tester, voce);
    await next(tester);

    // Sem CNPJ, só o campo dele aparece.
    expect(find.byKey(const Key('onboarding-razaoSocial')), findsNothing);
    await fill(tester, {'empresaCnpj': '11222333000181'});
    expect(cnpj.consultas, ['11222333000181']);
    // O CEP da Receita também é conferido nos Correios.
    expect(cep.consultas, ['01310100']);
    expect(find.byKey(const Key('onboarding-cnpj-resumo')), findsOneWidget);
    expect(find.text('Mercado Bom'), findsOneWidget);
    expect(find.text('MERCADO BOM LTDA'), findsOneWidget);
    expect(find.textContaining('Avenida Paulista, 1000'), findsOneWidget);
    expect(find.textContaining('(11) 3333-4444'), findsOneWidget);
    // Tudo veio completo: nenhum campo para preencher.
    expect(find.text('Complete os dados'), findsNothing);
    await next(tester);

    expect(find.text('Tudo certo?'), findsOneWidget);
    expect(find.text('Ana Silva'), findsOneWidget);
    expect(find.text('Mercado Bom'), findsOneWidget);

    expect(find.byKey(const Key('onboarding-review-condominio')), findsNothing);

    // Corrigir um item volta à etapa dele com o valor preservado.
    await tester.tap(find.byKey(const Key('onboarding-review-gestor')));
    await tester.pumpAndSettle();
    expect(find.text('Sobre você'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    await next(tester);
    await next(tester);

    await next(tester);
    final sent = repository.sent!;
    expect(sent['gestor']['cpf'], '52998224725');
    // O back lê a data em dd/MM/yyyy.
    expect(sent['gestor']['dataNascimento'], '05/03/1990');
    expect(sent['gestor']['roleUser'], 'ADMIN');
    expect(sent['empresa']['cnpj'], '11222333000181');
    expect(sent['empresa']['razaoSocial'], 'MERCADO BOM LTDA');
    expect(sent['empresa']['nomeFantasia'], 'Mercado Bom');
    expect(sent['empresa']['email'], 'contato@bom.com');
    expect(sent['empresa']['telefone'], '1133334444');
    expect(sent['empresa']['cep'], '01310100');
    expect(sent['empresa']['numero'], '1000');
    expect(sent['empresa']['estado'], 'SP');
    // Condomínio e Terminal ficam para depois, pelo painel.
    expect(sent.containsKey('condominio'), isFalse);
    expect(sent.containsKey('terminal'), isFalse);
    expect(find.text('Cadastro concluído'), findsOneWidget);

    // Entra como o gestor novo para cair direto no painel.
    expect(logins.last, ('52998224725', 'segredo123'));
    expect(
      find.textContaining('cadastre o primeiro condomínio'),
      findsOneWidget,
    );
  });

  testWidgets('o que a Receita não informa fica para preencher', (
    tester,
  ) async {
    await pump(
      tester,
      cnpjService: FakeCnpjService(
        empresas: {
          '11222333000181': const DadosCnpj(
            cnpj: '11222333000181',
            razaoSocial: 'MERCADO BOM LTDA',
            cep: '01310100',
            logradouro: 'Avenida Paulista',
            numero: '1000',
            bairro: 'Bela Vista',
            cidade: 'São Paulo',
            uf: 'SP',
          ),
        },
      ),
    );
    await fill(tester, voce);
    await next(tester);
    await fill(tester, {'empresaCnpj': '11222333000181'});

    expect(find.text('Complete os dados'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-nomeFantasia')), findsOneWidget);
    expect(find.byKey(const Key('onboarding-empresaEmail')), findsOneWidget);
    expect(find.byKey(const Key('onboarding-empresaTelefone')), findsOneWidget);
    expect(find.byKey(const Key('onboarding-logradouro')), findsNothing);

    await next(tester);
    expect(find.text('Sua empresa'), findsOneWidget);
    // O campo continua na tela enquanto se digita nele.
    await fill(tester, {'nomeFantasia': 'M'});
    expect(find.byKey(const Key('onboarding-nomeFantasia')), findsOneWidget);
    await fill(tester, {
      'nomeFantasia': 'Mercado Bom',
      'empresaEmail': 'contato@bom.com',
      'empresaTelefone': '11912345678',
    });
    await next(tester);
    expect(find.text('Tudo certo?'), findsOneWidget);
  });

  testWidgets('Editar abre todos os campos da empresa preenchidos', (
    tester,
  ) async {
    await pump(tester);
    await fill(tester, voce);
    await next(tester);
    await fill(tester, {'empresaCnpj': '11222333000181'});
    await tester.tap(find.byKey(const Key('onboarding-editar-empresa')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboarding-cnpj-resumo')), findsNothing);
    expect(campo(tester, 'razaoSocial').controller!.text, 'MERCADO BOM LTDA');
    expect(campo(tester, 'cidade').controller!.text, 'São Paulo');
    // Cidade e UF confirmadas pelo CEP ficam travadas.
    expect(campo(tester, 'cidade').readOnly, isTrue);
    expect(campo(tester, 'logradouro').readOnly, isFalse);
  });

  testWidgets('CNPJ com dígito errado não é buscado e barra o avanço', (
    tester,
  ) async {
    await pump(tester);
    await fill(tester, voce);
    await next(tester);
    await fill(tester, {'empresaCnpj': '12345678000199'});
    expect(cnpj.consultas, isEmpty);
    await next(tester);
    expect(find.text('CNPJ inválido. Confira os números'), findsOneWidget);
    expect(find.text('Sua empresa'), findsOneWidget);
  });

  testWidgets('CNPJ fora da Receita libera o preenchimento manual', (
    tester,
  ) async {
    await pump(tester, cnpjService: FakeCnpjService(empresas: {}));
    await fill(tester, voce);
    await next(tester);
    await fill(tester, {'empresaCnpj': '11222333000181'});
    expect(
      find.text('CNPJ não encontrado na Receita. Preencha os dados abaixo.'),
      findsOneWidget,
    );
    await next(tester);
    expect(find.text('Sua empresa'), findsOneWidget);

    await fill(tester, {
      'razaoSocial': 'Mercado Bom LTDA',
      'nomeFantasia': 'Mercado Bom',
      'empresaEmail': 'contato@bom.com',
      'empresaTelefone': '11912345678',
      'cep': '01310100',
    });
    expect(campo(tester, 'logradouro').controller!.text, 'Avenida Paulista');
    await fill(tester, {'numero': '1000'});
    await next(tester);
    expect(find.text('Tudo certo?'), findsOneWidget);
  });

  testWidgets('sem conexão, CNPJ e CEP liberam o preenchimento manual', (
    tester,
  ) async {
    await pump(
      tester,
      cepFalha: true,
      cnpjService: FakeCnpjService(falhar: true),
    );
    await fill(tester, voce);
    await next(tester);
    await fill(tester, {'empresaCnpj': '11222333000181'});
    expect(
      find.text(
        'Não foi possível consultar o CNPJ agora. Preencha os dados abaixo.',
      ),
      findsOneWidget,
    );
    await fill(tester, {'cep': '01310100'});
    expect(
      find.text(
        'Não foi possível buscar o endereço. Preencha os campos abaixo.',
      ),
      findsOneWidget,
    );
    await fill(tester, {
      'razaoSocial': 'Mercado Bom LTDA',
      'nomeFantasia': 'Mercado Bom',
      'empresaEmail': 'contato@bom.com',
      'empresaTelefone': '11912345678',
      'numero': '1000',
      'logradouro': 'Av. Paulista',
      'bairro': 'Bela Vista',
      'cidade': 'São Paulo',
      'estado': 'SP',
    });
    await next(tester);
    expect(find.text('Tudo certo?'), findsOneWidget);
  });

  testWidgets('CEP inexistente barra o avanço', (tester) async {
    await pump(tester, cnpjService: FakeCnpjService(empresas: {}));
    await fill(tester, voce);
    await next(tester);
    await fill(tester, {'empresaCnpj': '11222333000181'});
    await fill(tester, {
      'razaoSocial': 'Mercado Bom LTDA',
      'nomeFantasia': 'Mercado Bom',
      'empresaEmail': 'contato@bom.com',
      'empresaTelefone': '11912345678',
      'cep': '99999999',
      'numero': '10',
      'logradouro': 'Rua A',
      'bairro': 'Centro',
      'cidade': 'Cidade',
      'estado': 'SP',
    });
    expect(find.text('CEP não encontrado'), findsOneWidget);
    await next(tester);
    expect(find.text('Sua empresa'), findsOneWidget);
  });

  testWidgets('tela larga põe a marca e as etapas num painel lateral', (
    tester,
  ) async {
    await pump(tester);
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();

    expect(find.text('Cadastre sua empresa'), findsOneWidget);
    expect(find.text('Sobre você'), findsOneWidget);
    // Lista vertical numerada no painel, à esquerda do formulário.
    expect(find.text('2'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Empresa')).dx,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('onboarding-gestorNome'))).dx,
      ),
    );
    expect(tester.takeException(), isNull);

    await fill(tester, voce);
    await next(tester);
    await fill(tester, {'empresaCnpj': '11222333000181'});
    expect(find.byKey(const Key('onboarding-cnpj-resumo')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fonte do sistema a 1,3× não estoura no celular', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester);
    expect(tester.takeException(), isNull);
    await fill(tester, voce);
    await next(tester);
    await fill(tester, {'empresaCnpj': '11222333000181'});
    expect(tester.takeException(), isNull);
    await next(tester);
    expect(find.text('Tudo certo?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('BrasilAPI: nomes e endereço com iniciais maiúsculas', () {
    final dados = CnpjService.fromBrasilApi('11222333000181', {
      'razao_social': 'MERCADO DO JOAO LTDA',
      'nome_fantasia': 'MERCADO DO JOAO',
      'descricao_tipo_de_logradouro': 'AVENIDA',
      'logradouro': 'PAULISTA',
      'numero': '1000',
      'bairro': 'BELA VISTA',
      'municipio': 'SAO PAULO',
      'uf': 'sp',
      'cep': '01310-100',
      'ddd_telefone_1': '11 33334444',
      'email': 'CONTATO@JOAO.COM',
      'descricao_situacao_cadastral': 'BAIXADA',
    });
    expect(dados.razaoSocial, 'MERCADO DO JOAO LTDA');
    expect(dados.nomeFantasia, 'Mercado do Joao');
    expect(dados.logradouro, 'Avenida Paulista');
    expect(dados.cidade, 'Sao Paulo');
    expect(dados.uf, 'SP');
    expect(dados.cep, '01310100');
    expect(dados.telefone, '1133334444');
    expect(dados.email, 'contato@joao.com');
    expect(dados.ativa, isFalse);
  });
}
