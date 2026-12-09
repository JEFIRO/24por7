import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_client.dart';
import 'operational_repository.dart';

/// Link fixo de entrada de um Condomínio no App Cliente (QR na parede, link
/// no grupo). O primeiro GET já cria o código; não existe estado "sem link".
class LinkEntrada {
  const LinkEntrada({
    required this.condominioId,
    required this.condominioNome,
    required this.codigo,
    this.url,
    this.geradoEm,
  });

  final String condominioId;
  final String condominioNome;

  /// 12 caracteres de `23456789ABCDEFGHJKMNPQRSTUVWXYZ`, sem separador.
  final String codigo;

  /// `https://<dominio>/entrar/<codigo>`; nulo quando o servidor não tem o
  /// endereço do link configurado.
  final String? url;
  final DateTime? geradoEm;

  factory LinkEntrada.fromJson(Map<String, dynamic> json) {
    final url = json['url']?.toString().trim();
    return LinkEntrada(
      condominioId: json['condominioId']?.toString() ?? '',
      condominioNome: json['condominioNome']?.toString() ?? 'Condomínio',
      codigo: json['codigo']?.toString() ?? '',
      url: url == null || url.isEmpty ? null : url,
      geradoEm: DateTime.tryParse(
        json['geradoEm']?.toString() ?? '',
      )?.toLocal(),
    );
  }

  /// Código em blocos de 4 (`K7M2-QX9P-4HTR`), como o cliente digita.
  String get codigoFormatado => formatarCodigoEntrada(codigo);

  /// Domínio e caminho, sem o esquema (`app.dominio.com/entrar/K7M2…`).
  String? get urlCurta => url?.replaceFirst(RegExp(r'^https?://'), '');

  /// Só o domínio, para o rodapé do cartaz.
  String? get dominio => url == null ? null : Uri.tryParse(url!)?.host;

  /// Texto da mensagem para o grupo do condomínio.
  String get mensagemCompartilhar =>
      'Agora o $condominioNome tem o App 24/7! Toque no link para entrar: '
      '$url\nSe pedir, o código é $codigoFormatado.';
}

String formatarCodigoEntrada(String codigo) {
  final limpo = codigo.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  final blocos = <String>[
    for (var i = 0; i < limpo.length; i += 4)
      limpo.substring(i, i + 4 > limpo.length ? limpo.length : i + 4),
  ];
  return blocos.join('-');
}

class LinkEntradaRepository {
  LinkEntradaRepository({ApiClient? client, OperationalRepository? operational})
    : client = client ?? ApiClient.instance,
      operational =
          operational ??
          OperationalRepository(client: client ?? ApiClient.instance);
  final ApiClient client;
  final OperationalRepository operational;

  static String _path(String condominioId) =>
      '/admin/app-cliente/condominios/$condominioId/link-entrada';

  Future<List<CondominioAdmin>> condominiosAtivos() async => [
    for (final item in await operational.condominios())
      if (item.ativo) item,
  ];

  /// Duas abas abrindo o primeiro link ao mesmo tempo podem colidir no
  /// servidor (`CONDOMINIO_LINK_CONCURRENT`): repete uma vez sem avisar.
  Future<LinkEntrada> carregar(String condominioId) async {
    try {
      return await _get(condominioId);
    } on ApiException catch (error) {
      if (error.code != 'CONDOMINIO_LINK_CONCURRENT') rethrow;
      return _get(condominioId);
    }
  }

  Future<LinkEntrada> _get(String condominioId) async => LinkEntrada.fromJson(
    Map<String, dynamic>.from(await client.get(_path(condominioId)) as Map),
  );

  Future<LinkEntrada> regenerar(String condominioId) async =>
      LinkEntrada.fromJson(
        Map<String, dynamic>.from(
          await client.post('${_path(condominioId)}/regenerar', const {})
              as Map,
        ),
      );
}

/// Último Condomínio escolhido na tela do link, mantido entre aberturas.
abstract final class LinkEntradaSelecao {
  static const _key = 'link_entrada_condominio';
  static const _storage = FlutterSecureStorage();
  static String? _memoria;

  static Future<String?> ler() async {
    if (_memoria != null) return _memoria;
    try {
      return _memoria = await _storage.read(key: _key);
    } catch (_) {
      return null;
    }
  }

  static Future<void> salvar(String condominioId) async {
    _memoria = condominioId;
    try {
      await _storage.write(key: _key, value: condominioId);
    } catch (_) {
      // Sem armazenamento, vale só nesta sessão.
    }
  }
}
