import 'package:flutter/widgets.dart';

import '../../src/model/decimal_value.dart';

/// Validadores de formulário reaproveitados entre as telas. Cada um devolve a
/// mensagem de erro, ou null quando o valor vale.
abstract final class AppValidators {
  /// Campo de texto que não pode ficar vazio.
  static FormFieldValidator<String> obrigatorio(String mensagem) =>
      (value) => value == null || value.trim().isEmpty ? mensagem : null;

  /// Seleção (dropdown) que precisa de um valor.
  static FormFieldValidator<T> selecionado<T>(String mensagem) =>
      (value) => value == null ? mensagem : null;

  /// Texto opcional com limite de caracteres.
  static FormFieldValidator<String> maximo(int caracteres) =>
      (value) => (value?.trim().length ?? 0) > caracteres
      ? 'Use no máximo $caracteres caracteres'
      : null;

  /// Aplica os validadores em ordem e devolve o primeiro erro.
  static FormFieldValidator<String> todos(
    List<FormFieldValidator<String>> validadores,
  ) => (value) {
    for (final validador in validadores) {
      final erro = validador(value);
      if (erro != null) return erro;
    }
    return null;
  };

  /// Número com exatamente [quantidade] dígitos (CPF, CNPJ, CEP), aceitando a
  /// máscara. Com [opcional], vazio vale.
  static FormFieldValidator<String> digitos(
    int quantidade,
    String mensagem, {
    bool opcional = false,
    String vazio = 'Preencha este campo',
  }) => (value) {
    final digitos = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digitos.isEmpty) return opcional ? null : vazio;
    return digitos.length == quantidade ? null : mensagem;
  };

  static const _ufs = {
    'AC', 'AL', 'AP', 'AM', 'BA', 'CE', 'DF', 'ES', 'GO', 'MA', 'MT', 'MS', //
    'MG', 'PA', 'PB', 'PR', 'PE', 'PI', 'RJ', 'RN', 'RS', 'RO', 'RR', 'SC', //
    'SP', 'SE', 'TO',
  };

  /// Sigla de estado brasileira.
  static String? uf(String? value) {
    final texto = value?.trim().toUpperCase() ?? '';
    if (texto.isEmpty) return 'Informe a UF';
    return _ufs.contains(texto) ? null : 'UF inválida';
  }

  /// MAC opcional: 12 dígitos hexadecimais.
  static String? mac(String? value) {
    final hex = (value ?? '').replaceAll(RegExp('[^0-9A-Fa-f]'), '');
    if (hex.isEmpty) return null;
    return hex.length == 12 ? null : 'Use o formato AA:BB:CC:DD:EE:FF';
  }

  /// IP opcional: IPv4 (`192.168.0.10`) ou IPv6.
  static String? ip(String? value) {
    final texto = value?.trim() ?? '';
    if (texto.isEmpty) return null;
    final partes = texto.split('.');
    final ipv4 =
        partes.length == 4 &&
        partes.every((p) {
          final n = int.tryParse(p);
          return RegExp(r'^\d{1,3}$').hasMatch(p) && n != null && n <= 255;
        });
    final ipv6 =
        texto.contains(':') &&
        RegExp(r'^[0-9A-Fa-f:]{2,45}$').hasMatch(texto) &&
        ':'.allMatches(texto).length >= 2;
    return ipv4 || ipv6 ? null : 'IP inválido (ex.: 192.168.0.10)';
  }

  /// Quantidade com até [casas] casas decimais. Com [positiva], precisa ser
  /// maior que zero; com [maximo], não pode passar dele.
  static String? quantidade(
    String? value, {
    bool obrigatoria = true,
    bool positiva = true,
    int casas = 3,
    DecimalValue? maximo,
    String unidade = '',
    String vazio = 'Informe a quantidade',
    String naoPositiva = 'A quantidade deve ser maior que zero',
  }) {
    final texto = value?.trim() ?? '';
    if (texto.isEmpty) return obrigatoria ? vazio : null;
    final DecimalValue numero;
    try {
      numero = DecimalValue.parse(texto, maxScale: casas);
    } on FormatException {
      return 'Use um número com até $casas casas decimais';
    }
    if (positiva && !numero.isPositive) return naoPositiva;
    if (maximo != null && numero.scaledInteger > maximo.scaledInteger) {
      return 'Só há ${maximo.friendly}${unidade.isEmpty ? '' : ' $unidade'} disponível';
    }
    return null;
  }

  /// Valor em reais digitado com `DecimalInputFormatter` ("1.234,56").
  static String? valorPositivo(
    String? value, {
    String vazio = 'Informe o valor',
  }) {
    final digitos = value?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (digitos.isEmpty) return vazio;
    if (int.parse(digitos) <= 0) return 'O valor deve ser maior que zero';
    return null;
  }

  /// Chave de acesso da NF-e: exatamente 44 dígitos.
  static String? chaveNfe(String? value) {
    final digitos = value?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (digitos.isEmpty) return 'Informe a chave de acesso';
    if (digitos.length != 44) {
      return 'A chave de acesso deve ter 44 dígitos (faltam ${44 - digitos.length})';
    }
    return null;
  }
}
