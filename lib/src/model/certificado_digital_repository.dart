import 'dart:typed_data';

import 'api_client.dart';

/// Certificado digital A1 (e-CNPJ) da Empresa, usado para buscar NF-e na SEFAZ.
class CertificadoDigital {
  const CertificadoDigital({
    required this.cadastrado,
    required this.servidorConfigurado,
    this.titular,
    this.cnpj,
    this.validoAte,
    this.vencido = false,
  });

  final bool cadastrado;

  /// Falso quando o servidor não tem a chave para guardar o certificado.
  final bool servidorConfigurado;
  final String? titular;
  final String? cnpj;
  final DateTime? validoAte;
  final bool vencido;

  /// Vence em até 30 dias: hora de renovar.
  bool get venceEmBreve =>
      !vencido &&
      validoAte != null &&
      validoAte!.difference(DateTime.now()).inDays < 30;

  factory CertificadoDigital.fromJson(Map<String, dynamic> json) =>
      CertificadoDigital(
        cadastrado: json['cadastrado'] == true,
        servidorConfigurado: json['servidorConfigurado'] == true,
        titular: json['titular']?.toString(),
        cnpj: json['cnpj']?.toString(),
        validoAte: DateTime.tryParse(json['validoAte']?.toString() ?? ''),
        vencido: json['vencido'] == true,
      );
}

class CertificadoDigitalRepository {
  CertificadoDigitalRepository({ApiClient? client})
    : client = client ?? ApiClient.instance;
  final ApiClient client;

  static const _base = '/empresas/me/certificado-digital';

  Future<CertificadoDigital> buscar() async => _parse(await client.get(_base));

  Future<CertificadoDigital> enviar(
    Uint8List bytes,
    String fileName,
    String senha,
  ) async => _parse(
    await client.multipart(
      'POST',
      _base,
      fields: {'senha': senha},
      fileBytes: bytes,
      fileName: fileName,
    ),
  );

  Future<CertificadoDigital> remover() async =>
      _parse(await client.delete(_base));

  CertificadoDigital _parse(Object? json) =>
      CertificadoDigital.fromJson(Map<String, dynamic>.from(json as Map));
}
