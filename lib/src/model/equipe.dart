import 'api_client.dart';

/// Papel de quem acessa o painel. Só estes dois entram na equipe.
enum PapelEquipe {
  admin('ADMIN', 'Administrador'),
  gerente('GERENTE', 'Gerente');

  const PapelEquipe(this.api, this.label);
  final String api;
  final String label;

  String get descricao => switch (this) {
    PapelEquipe.gerente =>
      'Opera o painel: produtos, estoque, vendas, terminais.',
    PapelEquipe.admin => 'Tudo do Gerente e também gerencia a equipe.',
  };

  PapelEquipe get oposto =>
      this == PapelEquipe.admin ? PapelEquipe.gerente : PapelEquipe.admin;

  static PapelEquipe fromApi(Object? value) =>
      value?.toString() == 'ADMIN' ? PapelEquipe.admin : PapelEquipe.gerente;
}

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toUtc();

class MembroEquipe {
  const MembroEquipe({
    required this.id,
    required this.nome,
    required this.email,
    required this.papel,
    required this.ativo,
    required this.createdAt,
    this.sobrenome,
    this.ultimoLogin,
  });

  factory MembroEquipe.fromJson(Map<String, dynamic> json) => MembroEquipe(
    id: json['id'].toString(),
    nome: json['nome']?.toString() ?? '',
    sobrenome: json['sobrenome']?.toString(),
    email: json['email']?.toString() ?? '',
    papel: PapelEquipe.fromApi(json['papel']),
    ativo: json['ativo'] != false,
    ultimoLogin: _date(json['ultimoLogin']),
    createdAt: _date(json['createdAt']) ?? DateTime.now().toUtc(),
  );

  final String id, nome, email;
  final String? sobrenome;
  final PapelEquipe papel;
  final bool ativo;
  final DateTime? ultimoLogin;
  final DateTime createdAt;

  String get nomeCompleto => [
    nome,
    sobrenome,
  ].whereType<String>().where((p) => p.trim().isNotEmpty).join(' ');
}

class ConviteEquipe {
  const ConviteEquipe({
    required this.id,
    required this.nome,
    required this.email,
    required this.papel,
    required this.expiresAt,
    required this.createdAt,
    this.token,
    this.link,
  });

  factory ConviteEquipe.fromJson(Map<String, dynamic> json) => ConviteEquipe(
    id: json['id'].toString(),
    nome: json['nome']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    papel: PapelEquipe.fromApi(json['papel']),
    expiresAt: _date(json['expiresAt']) ?? DateTime.now().toUtc(),
    createdAt: _date(json['createdAt']) ?? DateTime.now().toUtc(),
    token: _blankToNull(json['token']),
    link: _blankToNull(json['link']),
  );

  final String id, nome, email;
  final PapelEquipe papel;
  final DateTime expiresAt, createdAt;

  /// Só vêm na resposta de criação; a lista de pendentes não os traz.
  final String? token, link;
}

/// O que a tela pública de aceite mostra antes de pedir CPF e senha.
class ConvitePublico {
  const ConvitePublico({
    required this.empresaNome,
    required this.nome,
    required this.emailMascarado,
    required this.papel,
    required this.expiresAt,
  });

  factory ConvitePublico.fromJson(Map<String, dynamic> json) => ConvitePublico(
    empresaNome: json['empresaNome']?.toString() ?? '',
    nome: json['nome']?.toString() ?? '',
    emailMascarado: json['emailMascarado']?.toString() ?? '',
    papel: PapelEquipe.fromApi(json['papel']),
    expiresAt: _date(json['expiresAt']) ?? DateTime.now().toUtc(),
  );

  final String empresaNome, nome, emailMascarado;
  final PapelEquipe papel;
  final DateTime expiresAt;
}

String? _blankToNull(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

/// Mensagens das ações da tela Equipe, decididas pelo `code` da API.
String equipeErrorMessage(Object error) {
  if (error is! ApiException) return 'Algo deu errado. Tente de novo.';
  return switch (error.code) {
    'LAST_ADMIN' => 'A empresa precisa de pelo menos um administrador ativo.',
    'STAFF_SELF_CHANGE' => 'Você não pode alterar o seu próprio acesso.',
    'STAFF_MEMBER_NOT_FOUND' => 'Membro não encontrado.',
    'STAFF_MANAGEMENT_FORBIDDEN' =>
      'Somente um administrador pode gerenciar a equipe.',
    'STAFF_INVITATION_NOT_PENDING' => 'Este convite já foi usado ou expirou.',
    'STAFF_INVITATION_NOT_FOUND' => 'Este convite não existe mais.',
    _ when error.isConnectionProblem =>
      'Não foi possível concluir. Verifique sua conexão.',
    _ => error.friendlyMessage,
  };
}
