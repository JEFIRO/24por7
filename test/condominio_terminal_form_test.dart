import 'package:app_24por7/core/formatters/app_validators.dart';
import 'package:app_24por7/core/formatters/text_input_formatters.dart';
import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/operational_repository.dart';
import 'package:app_24por7/src/page/condominio_form_page.dart';
import 'package:app_24por7/src/page/terminal_form_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support_cep.dart';

class _FakeRepository extends OperationalRepository {
  _FakeRepository() : super(client: ApiClient());
  Map<String, Object?>? condominio;
  Map<String, Object?>? terminal;

  @override
  Future<CondominioAdmin> salvarCondominio({
    String? id,
    required String nome,
    String? cnpj,
    required AddressAdmin endereco,
  }) async {
    condominio = {
      'nome': nome,
      'cnpj': cnpj,
      'cep': endereco.cep,
      'estado': endereco.estado,
    };
    return CondominioAdmin.fromJson({'idCondominio': 'c1', 'nome': nome});
  }

  @override
  Future<TerminalAdmin> salvarTerminal({
    String? id,
    required String condominioId,
    required String nome,
    String? serialNumber,
    String? macAddress,
    String? ipAddress,
  }) async {
    terminal = {
      'condominioId': condominioId,
      'nome': nome,
      'mac': macAddress,
      'ip': ipAddress,
    };
    return TerminalAdmin.fromJson({'id': 't1', 'nome': nome});
  }
}

Future<void> _open(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(1280, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => page),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.widgetWithText(TextField, label);

void main() {
  testWidgets('novo condomínio é uma tela com validação e máscaras', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _open(
      tester,
      CondominioFormPage(repository: repository, cepService: FakeCepService()),
    );

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Novo condomínio'), findsOneWidget);

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Informe o nome'), findsOneWidget);
    expect(find.text('Informe o CEP'), findsOneWidget);
    expect(find.text('Informe a rua'), findsOneWidget);
    expect(find.text('Informe a UF'), findsOneWidget);
    expect(repository.condominio, isNull);

    await tester.enterText(_field('Nome do condomínio'), 'Residencial Sol');
    await tester.enterText(_field('CNPJ (opcional)'), '1122233300018');
    await tester.enterText(_field('CEP'), '99999999');
    await tester.enterText(_field('Número'), '100');
    await tester.enterText(_field('Rua ou avenida'), 'Av. Paulista');
    await tester.enterText(_field('Bairro'), 'Bela Vista');
    await tester.enterText(_field('Cidade'), 'São Paulo');
    await tester.enterText(_field('UF'), 'xx');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    // Máscaras aplicadas; CNPJ incompleto, CEP inexistente e UF inexistente
    // barram.
    expect(find.text('99999-999'), findsOneWidget);
    expect(find.text('O CNPJ tem 14 números'), findsOneWidget);
    expect(find.text('CEP não encontrado'), findsOneWidget);
    expect(find.text('UF inválida'), findsOneWidget);
    expect(repository.condominio, isNull);

    // CNPJ com dígito verificador errado também barra.
    await tester.enterText(_field('CNPJ (opcional)'), '11222333000182');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('CNPJ inválido. Confira os números'), findsOneWidget);

    // CEP real: o endereço vem preenchido e cidade/UF ficam travadas.
    await tester.enterText(_field('CNPJ (opcional)'), '11222333000181');
    await tester.enterText(_field('CEP'), '01310100');
    await tester.pumpAndSettle();
    expect(find.text('Avenida Paulista'), findsOneWidget);
    expect(find.text('SP'), findsWidgets);
    expect(tester.widget<TextField>(_field('UF')).readOnly, isTrue);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repository.condominio, {
      'nome': 'Residencial Sol',
      'cnpj': '11222333000181',
      'cep': '01310100',
      'estado': 'SP',
    });
    expect(find.byType(CondominioFormPage), findsNothing);
  });

  testWidgets('novo Terminal pede só condomínio e nome; sem dados técnicos', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _open(
      tester,
      TerminalFormPage(
        repository: repository,
        condominios: [
          CondominioAdmin.fromJson({'idCondominio': 'c1', 'nome': 'Um'}),
          CondominioAdmin.fromJson({'idCondominio': 'c2', 'nome': 'Dois'}),
        ],
      ),
    );

    // Série, MAC e IP vêm do pareamento (QR Code ou código).
    expect(find.text('Dados técnicos'), findsNothing);
    expect(find.text('Endereço MAC'), findsNothing);
    expect(find.text('IP local'), findsNothing);
    expect(find.text('Número de série'), findsNothing);

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Escolha o condomínio'), findsOneWidget);
    expect(find.text('Informe o nome'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dois').last);
    await tester.pumpAndSettle();
    await tester.enterText(_field('Nome do Terminal'), 'Portaria');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repository.terminal, {
      'condominioId': 'c2',
      'nome': 'Portaria',
      'mac': null,
      'ip': null,
    });
  });

  testWidgets('editar Terminal mantém MAC e IP gravados pelo pareamento', (
    tester,
  ) async {
    final repository = _FakeRepository();
    await _open(
      tester,
      TerminalFormPage(
        repository: repository,
        condominios: [
          CondominioAdmin.fromJson({'idCondominio': 'c1', 'nome': 'Um'}),
        ],
        current: TerminalAdmin.fromJson({
          'id': 't1',
          'nome': 'Portaria',
          'condominioId': 'c1',
          'macAddress': 'AA:BB:CC:DD:EE:FF',
          'ipAddress': '192.168.0.30',
        }),
      ),
    );
    await tester.enterText(_field('Nome do Terminal'), 'Portaria B');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repository.terminal, {
      'condominioId': 'c1',
      'nome': 'Portaria B',
      'mac': 'AA:BB:CC:DD:EE:FF',
      'ip': '192.168.0.30',
    });
  });

  test('validadores de UF, MAC e IP', () {
    expect(AppValidators.uf('sp'), isNull);
    expect(AppValidators.uf('ZZ'), 'UF inválida');
    expect(AppValidators.mac(''), isNull);
    expect(AppValidators.ip('10.0.0.1'), isNull);
    expect(AppValidators.ip('fe80::1'), isNull);
    expect(AppValidators.ip('1.2.3'), isNotNull);
    expect(
      const MacAddressInputFormatter().apply('aa-bb-cc-dd-ee-ff-11'),
      'AA:BB:CC:DD:EE:FF',
    );
  });
}
