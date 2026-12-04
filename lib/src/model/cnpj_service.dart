import 'dart:convert';

import 'package:http/http.dart' as http;

/// Dados públicos de um CNPJ na Receita Federal, já no formato do cadastro.
/// Campos que a Receita não informa chegam vazios.
class DadosCnpj {
  const DadosCnpj({
    required this.cnpj,
    this.razaoSocial = '',
    this.nomeFantasia = '',
    this.email = '',
    this.telefone = '',
    this.cep = '',
    this.logradouro = '',
    this.numero = '',
    this.bairro = '',
    this.cidade = '',
    this.uf = '',
    this.situacao = '',
  });

  final String cnpj;
  final String razaoSocial;
  final String nomeFantasia;
  final String email;

  /// Só números, com DDD.
  final String telefone;

  /// Só números.
  final String cep;
  final String logradouro;
  final String numero;
  final String bairro;
  final String cidade;
  final String uf;

  /// Situação cadastral na Receita ("ATIVA", "BAIXADA"…).
  final String situacao;

  bool get ativa => situacao.isEmpty || situacao.toUpperCase() == 'ATIVA';
}

/// O CNPJ é válido mas não existe na Receita.
class CnpjNaoEncontrado implements Exception {
  const CnpjNaoEncontrado();
}

/// Consulta um CNPJ na BrasilAPI, pública e sem chave.
class CnpjService {
  CnpjService({
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 8),
  }) : _http = httpClient ?? http.Client();

  static final CnpjService instance = CnpjService();

  final http.Client _http;
  final Duration timeout;

  /// Lança [CnpjNaoEncontrado] quando o CNPJ não existe; outros erros indicam
  /// que a consulta falhou (sem internet, serviço fora do ar).
  Future<DadosCnpj> buscar(String cnpj) async {
    final digitos = cnpj.replaceAll(RegExp(r'\D'), '');
    if (digitos.length != 14) throw const CnpjNaoEncontrado();
    final response = await _http
        .get(Uri.parse('https://brasilapi.com.br/api/cnpj/v1/$digitos'))
        .timeout(timeout);
    if (response.statusCode == 404 || response.statusCode == 400) {
      throw const CnpjNaoEncontrado();
    }
    if (response.statusCode != 200) {
      throw http.ClientException('BrasilAPI ${response.statusCode}');
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    if (json is! Map) throw const CnpjNaoEncontrado();
    return fromBrasilApi(digitos, json);
  }

  /// Converte a resposta da BrasilAPI. A Receita devolve tudo em maiúsculas:
  /// nomes e endereço vêm com as iniciais maiúsculas; a razão social fica
  /// como está registrada.
  static DadosCnpj fromBrasilApi(String cnpj, Map json) {
    String text(String key) => '${json[key] ?? ''}'.trim();
    String digits(String key) => text(key).replaceAll(RegExp(r'\D'), '');
    final tipo = text('descricao_tipo_de_logradouro');
    final rua = text('logradouro');
    final logradouro = [
      // "AVENIDA" + "PAULISTA"; alguns registros já trazem o tipo no nome.
      if (tipo.isNotEmpty && !rua.toUpperCase().startsWith(tipo.toUpperCase()))
        tipo,
      rua,
    ].join(' ');
    return DadosCnpj(
      cnpj: cnpj,
      razaoSocial: text('razao_social'),
      nomeFantasia: titleCase(text('nome_fantasia')),
      email: text('email').toLowerCase(),
      telefone: digits('ddd_telefone_1'),
      cep: digits('cep'),
      logradouro: titleCase(logradouro),
      numero: text('numero'),
      bairro: titleCase(text('bairro')),
      cidade: titleCase(text('municipio')),
      uf: text('uf').toUpperCase(),
      situacao: text('descricao_situacao_cadastral'),
    );
  }

  static const _minusculas = {'da', 'de', 'do', 'das', 'dos', 'e'};

  /// "MERCADO DO JOÃO" → "Mercado do João".
  static String titleCase(String value) {
    final words = value.trim().toLowerCase().split(RegExp(r'\s+'));
    return [
      for (final (i, word) in words.indexed)
        if (word.isEmpty)
          word
        else if (i > 0 && _minusculas.contains(word))
          word
        else
          word[0].toUpperCase() + word.substring(1),
    ].join(' ');
  }
}
