import 'package:app_24por7/src/model/cep_service.dart';

/// CepService sem rede: responde a partir de um mapa CEP → endereço. CEP fora
/// do mapa não existe; com [falhar], simula queda das duas APIs.
class FakeCepService extends CepService {
  FakeCepService({Map<String, EnderecoCep>? enderecos, this.falhar = false})
    : enderecos = enderecos ?? {'01310100': paulista};

  static const paulista = EnderecoCep(
    cep: '01310100',
    logradouro: 'Avenida Paulista',
    bairro: 'Bela Vista',
    cidade: 'São Paulo',
    uf: 'SP',
  );

  final Map<String, EnderecoCep> enderecos;
  final bool falhar;
  final consultas = <String>[];

  @override
  Future<EnderecoCep> buscar(String cep) async {
    consultas.add(cep);
    if (falhar) throw Exception('sem rede');
    return enderecos[cep] ?? (throw const CepNaoEncontrado());
  }
}
