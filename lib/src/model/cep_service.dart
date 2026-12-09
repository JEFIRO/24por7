import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

/// Endereço devolvido pela consulta de CEP.
class EnderecoCep {
  const EnderecoCep({
    required this.cep,
    required this.logradouro,
    required this.bairro,
    required this.cidade,
    required this.uf,
  });

  final String cep;
  final String logradouro;
  final String bairro;
  final String cidade;
  final String uf;
}

/// O CEP tem 8 números mas não existe nos Correios.
class CepNaoEncontrado implements Exception {
  const CepNaoEncontrado();
}

/// Consulta o endereço de um CEP no ViaCEP e, se ele falhar, na BrasilAPI.
/// As duas são públicas e não pedem chave.
class CepService {
  CepService({
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 6),
  }) : _http = httpClient ?? http.Client();

  static final CepService instance = CepService();

  final http.Client _http;
  final Duration timeout;

  /// Lança [CepNaoEncontrado] quando o CEP não existe; outros erros indicam
  /// que as duas consultas falharam (sem internet, serviço fora do ar).
  Future<EnderecoCep> buscar(String cep) async {
    final digitos = cep.replaceAll(RegExp(r'\D'), '');
    if (digitos.length != 8) throw const CepNaoEncontrado();
    try {
      return await _viaCep(digitos);
    } on CepNaoEncontrado {
      rethrow;
    } catch (_) {
      return _brasilApi(digitos);
    }
  }

  Future<EnderecoCep> _viaCep(String cep) async {
    final response = await _http
        .get(Uri.parse('https://viacep.com.br/ws/$cep/json/'))
        .timeout(timeout);
    if (response.statusCode == 400) throw const CepNaoEncontrado();
    if (response.statusCode != 200) {
      throw http.ClientException('ViaCEP ${response.statusCode}');
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    if (json is! Map || json['erro'] != null) throw const CepNaoEncontrado();
    return EnderecoCep(
      cep: cep,
      logradouro: '${json['logradouro'] ?? ''}'.trim(),
      bairro: '${json['bairro'] ?? ''}'.trim(),
      cidade: '${json['localidade'] ?? ''}'.trim(),
      uf: '${json['uf'] ?? ''}'.trim().toUpperCase(),
    );
  }

  Future<EnderecoCep> _brasilApi(String cep) async {
    final response = await _http
        .get(Uri.parse('https://brasilapi.com.br/api/cep/v1/$cep'))
        .timeout(timeout);
    if (response.statusCode == 404) throw const CepNaoEncontrado();
    if (response.statusCode != 200) {
      throw http.ClientException('BrasilAPI ${response.statusCode}');
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
    return EnderecoCep(
      cep: cep,
      logradouro: '${json['street'] ?? ''}'.trim(),
      bairro: '${json['neighborhood'] ?? ''}'.trim(),
      cidade: '${json['city'] ?? ''}'.trim(),
      uf: '${json['state'] ?? ''}'.trim().toUpperCase(),
    );
  }
}

enum CepStatus { inicial, buscando, encontrado, naoEncontrado, falhou }

/// Liga o campo de CEP aos campos de endereço de um formulário: ao completar
/// os 8 números, busca o endereço e preenche rua, bairro, cidade e UF.
///
/// Cidade e UF vindas dos Correios ficam travadas ([enderecoConfirmado]);
/// rua e bairro continuam editáveis, porque CEPs gerais de cidade pequena
/// voltam sem eles. Se a consulta falhar, nada trava e o usuário preenche.
class CepLookupController extends ChangeNotifier {
  CepLookupController({
    required this.cep,
    required this.logradouro,
    required this.bairro,
    required this.cidade,
    required this.uf,
    CepService? service,
  }) : _service = service ?? CepService.instance {
    _ultimo = _digitos(cep.text);
    cep.addListener(_onCepChanged);
  }

  final TextEditingController cep;
  final TextEditingController logradouro;
  final TextEditingController bairro;
  final TextEditingController cidade;
  final TextEditingController uf;
  final CepService _service;

  CepStatus _status = CepStatus.inicial;
  CepStatus get status => _status;
  String _ultimo = '';
  int _consulta = 0;
  bool _disposed = false;

  bool get buscando => _status == CepStatus.buscando;

  /// Cidade e UF vieram da consulta e não devem ser editadas à mão.
  bool get enderecoConfirmado => _status == CepStatus.encontrado;

  /// Validador do campo de CEP: 8 números e um CEP que existe.
  String? validator(String? value) {
    final digitos = _digitos(value ?? '');
    if (digitos.isEmpty) return 'Informe o CEP';
    if (digitos.length != 8) return 'O CEP tem 8 números';
    if (_status == CepStatus.naoEncontrado) return 'CEP não encontrado';
    return null;
  }

  /// Texto de apoio abaixo do campo de CEP.
  String? get helper => switch (_status) {
    CepStatus.buscando => 'Buscando endereço…',
    CepStatus.encontrado => 'Endereço preenchido pelo CEP.',
    CepStatus.falhou =>
      'Não foi possível buscar o endereço. Preencha os campos abaixo.',
    _ => null,
  };

  static String _digitos(String texto) => texto.replaceAll(RegExp(r'\D'), '');

  void _onCepChanged() {
    final digitos = _digitos(cep.text);
    if (digitos == _ultimo) return;
    _ultimo = digitos;
    if (digitos.length == 8) {
      buscar(digitos);
    } else if (_status != CepStatus.inicial) {
      _consulta++;
      _setStatus(CepStatus.inicial);
    }
  }

  @visibleForTesting
  Future<void> buscar(String digitos) async {
    final consulta = ++_consulta;
    _setStatus(CepStatus.buscando);
    try {
      final endereco = await _service.buscar(digitos);
      if (_disposed || consulta != _consulta) return;
      // CEP novo, endereço novo: troca o que havia. Rua e bairro vazios (CEP
      // geral) mantêm o que o usuário já digitou.
      if (endereco.logradouro.isNotEmpty) logradouro.text = endereco.logradouro;
      if (endereco.bairro.isNotEmpty) bairro.text = endereco.bairro;
      cidade.text = endereco.cidade;
      uf.text = endereco.uf;
      _setStatus(CepStatus.encontrado);
    } on CepNaoEncontrado {
      if (_disposed || consulta != _consulta) return;
      _setStatus(CepStatus.naoEncontrado);
    } catch (_) {
      if (_disposed || consulta != _consulta) return;
      _setStatus(CepStatus.falhou);
    }
  }

  void _setStatus(CepStatus status) {
    if (_disposed) return;
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    cep.removeListener(_onCepChanged);
    super.dispose();
  }
}
