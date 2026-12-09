import 'api_client.dart';
import 'equipe.dart';

/// Equipe da Empresa (ADMIN e GERENTE) e convites por link.
class EquipeRepository {
  EquipeRepository({ApiClient? client}) : client = client ?? ApiClient.instance;
  final ApiClient client;

  /// Papel de quem está logado; só ADMIN gerencia a equipe.
  bool get souAdmin => client.authenticatedUser?['role'] == 'ADMIN';

  String? get meuId => client.authenticatedUser?['userId']?.toString();

  Future<List<MembroEquipe>> membros() async =>
      ((await client.get('/admin/equipe')) as List)
          .map((e) => MembroEquipe.fromJson(e as Map<String, dynamic>))
          .toList();

  /// Envia só o campo que muda: `papel` ou `ativo`.
  Future<MembroEquipe> alterar(
    String id, {
    PapelEquipe? papel,
    bool? ativo,
  }) async {
    final data = await client.patch('/admin/equipe/$id', {
      'papel': ?papel?.api,
      'ativo': ?ativo,
    });
    return MembroEquipe.fromJson(data as Map<String, dynamic>);
  }

  Future<List<ConviteEquipe>> convitesPendentes() async =>
      ((await client.get('/admin/equipe/convites')) as List)
          .map((e) => ConviteEquipe.fromJson(e as Map<String, dynamic>))
          .toList();

  /// Cria (ou refaz) o convite. Convidar o mesmo e-mail de novo cancela o
  /// convite anterior. O link volta só nesta resposta.
  Future<ConviteEquipe> convidar({
    required String nome,
    required String email,
    required PapelEquipe papel,
  }) async {
    final data = await client.post('/admin/equipe/convites', {
      'nome': nome,
      'email': email,
      'papel': papel.api,
    });
    return ConviteEquipe.fromJson(data as Map<String, dynamic>);
  }

  Future<void> cancelarConvite(String id) =>
      client.delete('/admin/equipe/convites/$id');

  /// Rota pública: lê o convite pelo token do link ou pelo código do e-mail.
  Future<ConvitePublico> consultarConvite(String token) async {
    final data = await client.post('/auth/convite-equipe/consultar', {
      'token': token,
    }, authenticated: false);
    return ConvitePublico.fromJson(data as Map<String, dynamic>);
  }

  /// Rota pública: aceita o convite e abre a sessão como a pessoa convidada,
  /// do mesmo jeito que o login.
  Future<void> aceitarConvite({
    required String token,
    required String cpf,
    required String senha,
    String? sobrenome,
  }) async {
    final data = await client.post('/auth/convite-equipe/aceitar', {
      'token': token,
      'cpf': cpf,
      'senha': senha,
      if (sobrenome != null && sobrenome.trim().isNotEmpty)
        'sobrenome': sobrenome.trim(),
    }, authenticated: false);
    await client.startSession(data);
  }
}
