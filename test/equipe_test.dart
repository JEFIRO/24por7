import 'dart:convert';

import 'package:app_24por7/core/theme/app_theme.dart';
import 'package:app_24por7/src/model/api_client.dart';
import 'package:app_24por7/src/model/equipe.dart';
import 'package:app_24por7/src/model/equipe_repository.dart';
import 'package:app_24por7/src/page/convite_equipe_page.dart';
import 'package:app_24por7/src/page/equipe_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;

class _MemoryStorage implements SessionStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async => this.value = value;
  @override
  Future<void> clear() async => value = null;
}

typedef _Handler = Future<http.Response> Function(http.Request request);

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _erro(int status, String code, [String message = 'erro']) =>
    _json({'status': 'X', 'message': message, 'code': code}, status);

({ApiClient client, _MemoryStorage storage, List<http.Request> requests}) _api(
  _Handler handler, {
  String? token,
  Map<String, dynamic>? user,
}) {
  final requests = <http.Request>[];
  final storage = _MemoryStorage();
  final client = ApiClient(
    baseUrl: 'http://api',
    sessionStorage: storage,
    httpClient: MockClient((request) {
      requests.add(request);
      return handler(request);
    }),
  );
  client.token = token;
  client.authenticatedUser = user;
  return (client: client, storage: storage, requests: requests);
}

const _convitePublico = {
  'empresaNome': 'Mercado Bom Preço',
  'nome': 'Maria',
  'emailMascarado': 'm***@email.com',
  'papel': 'GERENTE',
  'expiresAt': '2026-12-07T15:00:00Z',
};

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: home,
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => Scaffold(body: Text('rota ${settings.name}')),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Map<String, dynamic> _membro(
  String id,
  String nome,
  String papel, {
  bool ativo = true,
  String? ultimoLogin,
}) => {
  'id': id,
  'nome': nome,
  'sobrenome': 'Souza',
  'email': '${nome.toLowerCase()}@empresa.com',
  'papel': papel,
  'ativo': ativo,
  'ultimoLogin': ultimoLogin,
  'createdAt': '2026-10-01T10:00:00Z',
};

void main() {
  setUpAll(() async {
    tz.initializeTimeZones();
    FlutterSecureStorage.setMockInitialValues({});
    await initializeDateFormatting('pt_BR');
  });

  group('ApiClient', () {
    test('rota pública não envia o JWT e 401 não encerra a sessão', () async {
      var encerrou = false;
      final api = _api(
        (_) async => _json({'message': 'senha'}, 401),
        token: 'jwt-admin',
      );
      api.client.onUnauthorized = () => encerrou = true;

      await expectLater(
        EquipeRepository(
          client: api.client,
        ).aceitarConvite(token: 't', cpf: '52998224725', senha: '12345678'),
        throwsA(isA<ApiException>()),
      );
      expect(api.requests.single.headers['Authorization'], isNull);
      expect(api.client.token, 'jwt-admin');
      expect(encerrou, isFalse);
    });

    test('403 USER_DISABLED encerra a sessão como um 401', () async {
      var encerrou = false;
      final api = _api(
        (_) async => _erro(403, 'USER_DISABLED'),
        token: 'jwt-gerente',
      );
      api.client.onUnauthorized = () => encerrou = true;

      await expectLater(
        api.client.get('/produtos'),
        throwsA(isA<ApiException>()),
      );
      expect(api.client.token, isNull);
      expect(encerrou, isTrue);
    });

    test('aceite grava a sessão e omite sobrenome vazio', () async {
      final api = _api(
        (_) async => _json({
          'token': 'jwt-maria',
          'user': {'userId': 'u9', 'nome': 'Maria', 'role': 'GERENTE'},
        }),
      );
      await EquipeRepository(client: api.client).aceitarConvite(
        token: 'tok',
        cpf: '52998224725',
        senha: 'SenhaForte123',
        sobrenome: '  ',
      );
      expect(jsonDecode(api.requests.single.body), {
        'token': 'tok',
        'cpf': '52998224725',
        'senha': 'SenhaForte123',
      });
      expect(api.client.token, 'jwt-maria');
      expect(api.client.authenticatedUser?['role'], 'GERENTE');
      expect(api.storage.value, contains('jwt-maria'));
    });

    test('PATCH envia só o campo que muda', () async {
      final api = _api(
        (_) async => _json(_membro('m2', 'Beto', 'ADMIN')),
        token: 'jwt',
      );
      await EquipeRepository(
        client: api.client,
      ).alterar('m2', papel: PapelEquipe.admin);
      expect(jsonDecode(api.requests.single.body), {'papel': 'ADMIN'});
      await EquipeRepository(client: api.client).alterar('m2', ativo: false);
      expect(jsonDecode(api.requests.last.body), {'ativo': false});
    });
  });

  test('código do convite aceita o link inteiro', () {
    expect(codigoDoConvite('  abc-123 '), 'abc-123');
    expect(
      codigoDoConvite('http://painel/convite-equipe?token=Koa_N-R0'),
      'Koa_N-R0',
    );
  });

  group('Aceite do convite', () {
    testWidgets('sem token mostra convite inválido', (tester) async {
      final api = _api((_) async => _json({}));
      await _pump(
        tester,
        ConviteEquipePage(
          token: '',
          repository: EquipeRepository(client: api.client),
        ),
      );
      expect(find.text('Convite inválido ou expirado'), findsOneWidget);
      expect(find.text('Ir para o login'), findsOneWidget);
      expect(api.requests, isEmpty);
    });

    testWidgets('404 na consulta mostra convite inválido', (tester) async {
      final api = _api((_) async => _erro(404, 'STAFF_INVITATION_INVALID'));
      await _pump(
        tester,
        ConviteEquipePage(
          token: 'tok',
          repository: EquipeRepository(client: api.client),
        ),
      );
      expect(find.text('Convite inválido ou expirado'), findsOneWidget);
    });

    testWidgets('mostra o convite, valida CPF e aceita', (tester) async {
      final api = _api((request) async {
        if (request.url.path.endsWith('/consultar')) {
          return _json(_convitePublico);
        }
        return _json({
          'token': 'jwt-maria',
          'user': {'userId': 'u9', 'nome': 'Maria', 'role': 'GERENTE'},
        });
      });
      await _pump(
        tester,
        ConviteEquipePage(
          token: 'tok',
          repository: EquipeRepository(client: api.client),
        ),
      );

      expect(find.text('Você foi convidado para a equipe'), findsOneWidget);
      expect(
        find.textContaining(
          'Mercado Bom Preço convidou Maria',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('como Gerente', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('válido até 07/12/2026 12:00'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('convite-cpf')),
        '11111111111',
      );
      await tester.enterText(
        find.byKey(const Key('convite-senha')),
        'SenhaForte123',
      );
      await tester.ensureVisible(find.byKey(const Key('convite-aceitar')));
      await tester.tap(find.byKey(const Key('convite-aceitar')));
      await tester.pumpAndSettle();
      expect(find.text('CPF inválido. Confira os números'), findsOneWidget);
      expect(api.requests.length, 1);

      await tester.enterText(
        find.byKey(const Key('convite-cpf')),
        '52998224725',
      );
      await tester.ensureVisible(find.byKey(const Key('convite-aceitar')));
      await tester.tap(find.byKey(const Key('convite-aceitar')));
      await tester.pumpAndSettle();

      expect(api.client.token, 'jwt-maria');
      expect(find.text('rota /dashboard'), findsOneWidget);
    });

    testWidgets('401 mostra o erro no campo Senha', (tester) async {
      final api = _api((request) async {
        if (request.url.path.endsWith('/consultar')) {
          return _json(_convitePublico);
        }
        return _json({'message': 'Credenciais inválidas'}, 401);
      });
      await _pump(
        tester,
        ConviteEquipePage(
          token: 'tok',
          repository: EquipeRepository(client: api.client),
        ),
      );
      await tester.enterText(
        find.byKey(const Key('convite-cpf')),
        '52998224725',
      );
      await tester.enterText(
        find.byKey(const Key('convite-senha')),
        'errada123',
      );
      await tester.ensureVisible(find.byKey(const Key('convite-aceitar')));
      await tester.tap(find.byKey(const Key('convite-aceitar')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Este CPF já tem conta no App 24/7. Digite a senha que você já usa nele.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('já é da equipe mostra banner com atalho ao login', (
      tester,
    ) async {
      final api = _api((request) async {
        if (request.url.path.endsWith('/consultar')) {
          return _json(_convitePublico);
        }
        return _erro(409, 'STAFF_ALREADY_MEMBER');
      });
      await _pump(
        tester,
        ConviteEquipePage(
          token: 'tok',
          repository: EquipeRepository(client: api.client),
        ),
      );
      await tester.enterText(
        find.byKey(const Key('convite-cpf')),
        '52998224725',
      );
      await tester.enterText(
        find.byKey(const Key('convite-senha')),
        'SenhaForte123',
      );
      await tester.ensureVisible(find.byKey(const Key('convite-aceitar')));
      await tester.tap(find.byKey(const Key('convite-aceitar')));
      await tester.pumpAndSettle();

      expect(
        find.text('Você já faz parte desta equipe. Entre com seu CPF e senha.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Ir para o login'));
      await tester.pumpAndSettle();
      expect(find.text('rota /login'), findsOneWidget);
    });

    testWidgets('código do convite: 404 fica no campo, válido abre o aceite', (
      tester,
    ) async {
      final api = _api((request) async {
        final token = jsonDecode(request.body)['token'];
        return token == 'bom'
            ? _json(_convitePublico)
            : _erro(404, 'STAFF_INVITATION_INVALID');
      });
      final repo = EquipeRepository(client: api.client);
      await _pump(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => abrirCodigoConvite(context, repository: repo),
              child: const Text('Recebi um convite'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Recebi um convite'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('convite-codigo')), ' ruim ');
      await tester.tap(find.byKey(const Key('convite-continuar')));
      await tester.pumpAndSettle();
      expect(find.text('Código inválido ou expirado.'), findsOneWidget);
      expect(jsonDecode(api.requests.single.body), {'token': 'ruim'});

      await tester.enterText(find.byKey(const Key('convite-codigo')), 'bom');
      await tester.tap(find.byKey(const Key('convite-continuar')));
      await tester.pumpAndSettle();
      expect(find.text('Você foi convidado para a equipe'), findsOneWidget);
      // Já chega no formulário: não consulta de novo.
      expect(api.requests.length, 2);
    });
  });

  group('Tela Equipe', () {
    final membros = [
      _membro('m1', 'Ana', 'ADMIN', ultimoLogin: '2026-12-03T12:00:00Z'),
      _membro('m2', 'Beto', 'GERENTE'),
    ];
    DateTime agora() => DateTime.utc(2026, 12, 5, 12);

    testWidgets('GERENTE vê a lista, sem convidar, pendentes nem ações', (
      tester,
    ) async {
      final api = _api(
        (request) async {
          expect(request.url.path, '/admin/equipe');
          return _json(membros);
        },
        token: 'jwt',
        user: {'userId': 'm2', 'role': 'GERENTE'},
      );
      await _pump(
        tester,
        EquipePage(
          repository: EquipeRepository(client: api.client),
          now: agora,
        ),
      );

      expect(find.text('Ana Souza'), findsOneWidget);
      expect(find.textContaining('há 2 dias'), findsOneWidget);
      expect(find.textContaining('Nunca acessou'), findsOneWidget);
      expect(find.text('Você'), findsOneWidget);
      expect(find.byKey(const Key('equipe-convidar')), findsNothing);
      expect(find.text('Convites pendentes'), findsNothing);
      expect(find.byIcon(Icons.more_horiz), findsNothing);
    });

    testWidgets('ADMIN não tem ações na própria linha e desativa outro', (
      tester,
    ) async {
      final api = _api(
        (request) async {
          if (request.method == 'PATCH') {
            return _json(_membro('m2', 'Beto', 'GERENTE', ativo: false));
          }
          if (request.url.path.endsWith('/convites')) return _json([]);
          return _json(membros);
        },
        token: 'jwt',
        user: {'userId': 'm1', 'role': 'ADMIN'},
      );
      await _pump(
        tester,
        EquipePage(
          repository: EquipeRepository(client: api.client),
          now: agora,
        ),
      );

      expect(find.byKey(const Key('equipe-acoes-m1')), findsNothing);
      expect(find.byKey(const Key('equipe-convidar')), findsOneWidget);
      await tester.tap(find.byKey(const Key('equipe-acoes-m2')));
      await tester.pumpAndSettle();
      expect(find.text('Tornar Administrador'), findsOneWidget);
      await tester.tap(find.text('Desativar acesso'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'A pessoa sai do painel imediatamente',
          findRichText: true,
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Desativar'));
      await tester.pumpAndSettle();

      expect(jsonDecode(api.requests.last.body), {'ativo': false});
      expect(find.text('Inativo'), findsOneWidget);
    });

    testWidgets('LAST_ADMIN vira mensagem clara', (tester) async {
      final api = _api(
        (request) async {
          if (request.method == 'PATCH') return _erro(409, 'LAST_ADMIN');
          if (request.url.path.endsWith('/convites')) return _json([]);
          return _json(membros);
        },
        token: 'jwt',
        user: {'userId': 'm2', 'role': 'ADMIN'},
      );
      await _pump(
        tester,
        EquipePage(repository: EquipeRepository(client: api.client)),
      );
      await tester.tap(find.byKey(const Key('equipe-acoes-m1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tornar Gerente'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('deixará de poder convidar', findRichText: true),
        findsOneWidget,
      );
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(
        find.text('A empresa precisa de pelo menos um administrador ativo.'),
        findsOneWidget,
      );
    });

    testWidgets('convidar mostra a confirmação com o link', (tester) async {
      var pendentes = <Map<String, dynamic>>[];
      final api = _api(
        (request) async {
          if (request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final convite = {
              'id': 'c1',
              ...body,
              'expiresAt': '2026-12-07T15:00:00Z',
              'createdAt': '2026-12-04T15:00:00Z',
            };
            pendentes = [convite];
            return _json({
              ...convite,
              'token': 'tok',
              'link': 'https://painel/convite-equipe?token=tok',
            }, 201);
          }
          if (request.url.path.endsWith('/convites')) return _json(pendentes);
          return _json(membros);
        },
        token: 'jwt',
        user: {'userId': 'm1', 'role': 'ADMIN'},
      );
      await _pump(
        tester,
        EquipePage(repository: EquipeRepository(client: api.client)),
      );

      await tester.tap(find.byKey(const Key('equipe-convidar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('convite-enviar')));
      await tester.pumpAndSettle();
      expect(find.text('Informe o nome'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('convite-nome')), 'Maria');
      await tester.enterText(
        find.byKey(const Key('convite-email')),
        'maria@email.com',
      );
      await tester.tap(find.byKey(const Key('convite-enviar')));
      await tester.pumpAndSettle();

      expect(
        jsonDecode(api.requests.firstWhere((r) => r.method == 'POST').body),
        {'nome': 'Maria', 'email': 'maria@email.com', 'papel': 'GERENTE'},
      );
      expect(find.byKey(const Key('convite-confirmacao')), findsOneWidget);
      expect(
        find.text('https://painel/convite-equipe?token=tok'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('convite-copiar-link')), findsOneWidget);
      String? copiado;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiado = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      await tester.ensureVisible(find.byKey(const Key('convite-copiar-link')));
      await tester.tap(find.byKey(const Key('convite-copiar-link')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(copiado, contains('/convite-equipe?token='));
      expect(find.text('Copiado'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Copiar link'), findsOneWidget);

      await tester.tap(find.byKey(const Key('convite-concluir')));
      await tester.pumpAndSettle();
      expect(find.text('Convites pendentes'), findsOneWidget);
      expect(find.textContaining('maria@email.com · Gerente'), findsOneWidget);
    });

    testWidgets('e-mail que já é da equipe fica no campo', (tester) async {
      final api = _api(
        (request) async {
          if (request.method == 'POST') {
            return _erro(409, 'STAFF_ALREADY_MEMBER');
          }
          if (request.url.path.endsWith('/convites')) return _json([]);
          return _json(membros);
        },
        token: 'jwt',
        user: {'userId': 'm1', 'role': 'ADMIN'},
      );
      await _pump(
        tester,
        EquipePage(repository: EquipeRepository(client: api.client)),
      );
      await tester.tap(find.byKey(const Key('equipe-convidar')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('convite-nome')), 'Ana');
      await tester.enterText(
        find.byKey(const Key('convite-email')),
        'ana@empresa.com',
      );
      await tester.tap(find.byKey(const Key('convite-enviar')));
      await tester.pumpAndSettle();
      expect(
        find.text('Este e-mail já é de alguém da equipe.'),
        findsOneWidget,
      );
    });

    testWidgets('cancelar convite remove da lista; desktop usa tabela', (
      tester,
    ) async {
      final api = _api(
        (request) async {
          if (request.method == 'DELETE') return http.Response('', 204);
          if (request.url.path.endsWith('/convites')) {
            return _json([
              {
                'id': 'c1',
                'nome': 'Maria',
                'email': 'maria@email.com',
                'papel': 'GERENTE',
                'expiresAt': '2026-12-07T15:00:00Z',
                'createdAt': '2026-12-04T15:00:00Z',
              },
            ]);
          }
          return _json(membros);
        },
        token: 'jwt',
        user: {'userId': 'm1', 'role': 'ADMIN'},
      );
      await _pump(
        tester,
        EquipePage(repository: EquipeRepository(client: api.client)),
        size: const Size(1366, 900),
      );

      expect(find.byType(DataTable), findsOneWidget);
      expect(find.text('Último acesso'), findsOneWidget);
      await tester.tap(find.byKey(const Key('convite-cancelar-c1')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('O link deixará de funcionar', findRichText: true),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Cancelar convite'));
      await tester.pumpAndSettle();

      expect(api.requests.last.method, 'DELETE');
      expect(api.requests.last.url.path, '/admin/equipe/convites/c1');
      expect(find.text('Convites pendentes'), findsNothing);
    });
  });
}
