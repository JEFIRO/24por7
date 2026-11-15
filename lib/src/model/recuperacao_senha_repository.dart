import 'api_client.dart';

/// Recuperação de senha sem login: o backend envia um código de 6 dígitos ao
/// e-mail cadastrado, troca o código por um token e o token pela nova senha.
class RecuperacaoSenhaRepository {
  RecuperacaoSenhaRepository({ApiClient? client})
    : client = client ?? ApiClient.instance;
  final ApiClient client;

  /// Não revela se o CPF existe: a resposta é sempre a mesma.
  Future<void> solicitar(String cpf) =>
      client.post('/user/recuperar', {'cpf': cpf}, authenticated: false);

  Future<String> validarCodigo(String cpf, String codigo) async {
    final data = await client.post('/user/validar', {
      'cpf': cpf,
      'code': codigo,
    }, authenticated: false);
    final token = data is Map ? data['token']?.toString() ?? '' : '';
    if (token.isEmpty) {
      throw const ApiException(
        'Código inválido',
        400,
        'PASSWORD_RESET_INVALID',
      );
    }
    return token;
  }

  Future<void> redefinir({
    required String cpf,
    required String token,
    required String novaSenha,
  }) => client.post('/user/redefinir-senha', {
    'cpf': cpf,
    'token': token,
    'novaSenha': novaSenha,
  }, authenticated: false);
}
