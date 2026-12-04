import 'package:app_24por7/core/formatters/app_validators.dart';
import 'package:app_24por7/core/formatters/mask_input_formatter.dart';
import 'package:app_24por7/core/formatters/quantity_input_formatter.dart';
import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/decimal_value.dart';
import 'package:app_24por7/src/model/estoque.dart';
import 'package:app_24por7/src/model/estoque_repository.dart';
import 'package:app_24por7/src/page/planograma_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepository extends EstoqueRepository {
  _FakeRepository() : super(client: ApiClient());
  final criados = <String>[];

  @override
  Future<List<Planograma>> planogramas() async => const [];

  @override
  Future<Planograma> criarPlanograma(String nome, String descricao) async {
    criados.add(nome);
    return Planograma.fromJson({'id': 'p1', 'nome': nome});
  }
}

void main() {
  group('QuantityInputFormatter', () {
    const positivo = QuantityInputFormatter();
    const comSinal = QuantityInputFormatter(signed: true);

    test('aceita só dígitos e uma vírgula, com até 3 casas', () {
      expect(positivo.apply('12a3'), '123');
      expect(positivo.apply('1.5'), '1,5');
      expect(positivo.apply('1,2,3'), '1,23');
      expect(positivo.apply('1,23456'), '1,234');
      expect(positivo.apply(',5'), '0,5');
    });

    test('sinal de menos só quando permitido', () {
      expect(positivo.apply('-3'), '3');
      expect(comSinal.apply('-3,5'), '-3,5');
      expect(comSinal.apply('3-'), '3');
    });

    test('sem casas decimais ignora o que vem depois da vírgula', () {
      expect(const QuantityInputFormatter(decimalDigits: 0).apply('4,5'), '4');
    });
  });

  test('máscara da chave da NF-e agrupa de 4 em 4 e para em 44 dígitos', () {
    final chave = MaskInputFormatter.chaveNfe.apply('1' * 50);
    expect(chave.replaceAll(' ', ''), '1' * 44);
    expect(chave.split(' '), hasLength(11));
  });

  group('AppValidators', () {
    test('quantidade', () {
      expect(AppValidators.quantidade(''), 'Informe a quantidade');
      expect(AppValidators.quantidade('', obrigatoria: false), isNull);
      expect(
        AppValidators.quantidade('0'),
        'A quantidade deve ser maior que zero',
      );
      expect(AppValidators.quantidade('0', positiva: false), isNull);
      expect(AppValidators.quantidade('2,'), contains('3 casas decimais'));
      expect(
        AppValidators.quantidade(
          '6',
          maximo: DecimalValue.parse('5'),
          unidade: 'UN',
        ),
        'Só há 5 UN disponível',
      );
    });

    test('CPF confere os dígitos verificadores', () {
      final cpf = AppValidators.cpf();
      expect(cpf(''), 'Informe o CPF');
      expect(AppValidators.cpf(opcional: true)(''), isNull);
      expect(cpf('123.456'), 'O CPF tem 11 números');
      expect(cpf('529.982.247-25'), isNull);
      expect(cpf('52998224724'), 'CPF inválido. Confira os números');
      expect(cpf('111.111.111-11'), 'CPF inválido. Confira os números');
    });

    test('CNPJ confere os dígitos verificadores, inclusive o alfanumérico', () {
      final cnpj = AppValidators.cnpj();
      expect(cnpj(''), 'Informe o CNPJ');
      expect(AppValidators.cnpj(opcional: true)(''), isNull);
      expect(cnpj('11.222.333/0001'), 'O CNPJ tem 14 números');
      expect(cnpj('11.222.333/0001-81'), isNull);
      expect(cnpj('12345678000199'), 'CNPJ inválido. Confira os números');
      expect(cnpj('00000000000000'), 'CNPJ inválido. Confira os números');
      // Exemplo da Receita Federal para o CNPJ alfanumérico.
      expect(AppValidators.cnpjValido('12.ABC.345/01DE-35'), isTrue);
    });

    test('chave da NF-e exige 44 dígitos', () {
      expect(AppValidators.chaveNfe(''), 'Informe a chave de acesso');
      expect(AppValidators.chaveNfe('1234'), contains('faltam 40'));
      expect(AppValidators.chaveNfe('1' * 44), isNull);
    });

    test('valor em reais', () {
      expect(AppValidators.valorPositivo(''), 'Informe o valor');
      expect(AppValidators.valorPositivo('0,00'), contains('maior que zero'));
      expect(AppValidators.valorPositivo('1.234,56'), isNull);
    });

    test('obrigatório e máximo', () {
      expect(AppValidators.obrigatorio('Falta')('  '), 'Falta');
      expect(AppValidators.maximo(3)('abcd'), contains('3 caracteres'));
      expect(AppValidators.maximo(3)('abc'), isNull);
    });
  });

  testWidgets('planograma sem nome não é criado', (tester) async {
    final repository = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PlanogramaPage(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Novo planograma'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Criar'));
    await tester.pump();
    expect(find.text('Informe o nome do planograma'), findsOneWidget);
    expect(repository.criados, isEmpty);

    await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'Gelados');
    await tester.tap(find.text('Criar'));
    await tester.pumpAndSettle();
    expect(repository.criados, ['Gelados']);
  });
}
