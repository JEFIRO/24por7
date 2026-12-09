import 'api_client.dart';

class MercadoPagoSetup {
  const MercadoPagoSetup({
    required this.contaVinculada,
    required this.maquininhaVinculada,
    required this.configuracaoCompleta,
    required this.quantidadeTerminais,
    required this.quantidadeMaquininhasVinculadas,
    this.dataVinculacao,
  });

  final bool contaVinculada;
  final bool maquininhaVinculada;
  final bool configuracaoCompleta;
  final int quantidadeTerminais;
  final int quantidadeMaquininhasVinculadas;
  final DateTime? dataVinculacao;

  factory MercadoPagoSetup.fromJson(
    Map<String, dynamic> json,
  ) => MercadoPagoSetup(
    contaVinculada: json['contaVinculada'] == true,
    maquininhaVinculada: json['maquininhaVinculada'] == true,
    configuracaoCompleta: json['configuracaoCompleta'] == true,
    quantidadeTerminais: (json['quantidadeTerminais'] as num?)?.toInt() ?? 0,
    quantidadeMaquininhasVinculadas:
        (json['quantidadeMaquininhasVinculadas'] as num?)?.toInt() ?? 0,
    dataVinculacao: DateTime.tryParse(json['dataVinculacao']?.toString() ?? ''),
  );
}

class MercadoPagoPoint {
  const MercadoPagoPoint({
    required this.id,
    this.posId,
    this.store,
    this.externalPosId,
    this.operationMode,
    required this.vinculado,
    this.terminalInternoId,
  });

  final String id;
  final String? posId;
  final String? store;
  final String? externalPosId;
  final String? operationMode;
  final bool vinculado;
  final String? terminalInternoId;

  /// Nome para exibir: o Mercado Pago costuma mandar `externalPosId` vazio.
  String get label => externalPosId ?? (posId != null ? 'Point $posId' : id);

  factory MercadoPagoPoint.fromJson(Map<String, dynamic> json) =>
      MercadoPagoPoint(
        id: json['id']?.toString() ?? '',
        posId: _blank(json['posId']),
        store: _blank(json['store']),
        externalPosId: _blank(json['externalPosId']),
        operationMode: _blank(json['operationMode']),
        vinculado: json['vinculado'] == true,
        terminalInternoId: json['terminalInternoId']?.toString(),
      );
}

/// Conta e Points da Empresa, para as telas que mostram a maquininha de cada
/// Terminal.
class MercadoPagoResumo {
  const MercadoPagoResumo({
    required this.contaVinculada,
    this.points = const [],
  });

  static const semConta = MercadoPagoResumo(contaVinculada: false);

  final bool contaVinculada;
  final List<MercadoPagoPoint> points;

  /// Points da conta que ainda não estão em nenhum Terminal.
  List<MercadoPagoPoint> get disponiveis =>
      points.where((point) => !point.vinculado).toList();

  MercadoPagoPoint? pointPorId(String? id) {
    if (id == null) return null;
    for (final point in points) {
      if (point.id == id) return point;
    }
    return null;
  }

  /// Nome da Point gravada no Terminal; o id cru se ela sumiu da conta.
  String rotulo(String pointId) =>
      pointPorId(pointId)?.label ?? 'Point $pointId';
}

class MercadoPagoRepository {
  MercadoPagoRepository({ApiClient? client})
    : client = client ?? ApiClient.instance;
  final ApiClient client;

  Future<MercadoPagoSetup> status() async => MercadoPagoSetup.fromJson(
    Map<String, dynamic>.from(await client.get('/mercado-pago/status') as Map),
  );

  Future<List<MercadoPagoPoint>> points() async =>
      ((await client.get('/mercado-pago/terminais')) as List)
          .whereType<Map>()
          .map(
            (value) =>
                MercadoPagoPoint.fromJson(Map<String, dynamic>.from(value)),
          )
          .toList();

  /// Conta e Points juntas. Sem conta vinculada, não consulta as Points.
  Future<MercadoPagoResumo> resumo() async {
    final setup = await status();
    if (!setup.contaVinculada) return MercadoPagoResumo.semConta;
    return MercadoPagoResumo(contaVinculada: true, points: await points());
  }

  /// Falha da última autorização (guardada 10 min pelo backend); null se não houve.
  Future<String?> resultadoOauth() async {
    final data = await client.get('/mercado-pago/oauth/result');
    return data is Map ? _blank(data['message']) : null;
  }

  Future<Uri> oauthUrl() => client.authenticatedRedirect('/mercado-pago/oauth');

  Future<void> vincular(String terminalId, String pointId) => client.put(
    '/terminais/$terminalId/mercado-pago',
    {'mercadoPagoTerminalId': pointId},
  );

  /// Desvincula a conta da Empresa; o backend também solta as Points.
  Future<void> desvincularConta() => client.delete('/mercado-pago/conta');

  Future<void> desvincular(String terminalId) =>
      client.delete('/terminais/$terminalId/mercado-pago');
}

String? _blank(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}
