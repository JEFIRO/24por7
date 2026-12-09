import 'package:app_24por7/src/model/cnpj_service.dart';

/// CnpjService sem rede: responde a partir de um mapa CNPJ → dados. CNPJ fora
/// do mapa não existe; com [falhar], simula a BrasilAPI fora do ar.
class FakeCnpjService extends CnpjService {
  FakeCnpjService({Map<String, DadosCnpj>? empresas, this.falhar = false})
    : empresas = empresas ?? {mercadoBom.cnpj: mercadoBom};

  static const mercadoBom = DadosCnpj(
    cnpj: '11222333000181',
    razaoSocial: 'MERCADO BOM LTDA',
    nomeFantasia: 'Mercado Bom',
    email: 'contato@bom.com',
    telefone: '1133334444',
    cep: '01310100',
    logradouro: 'Avenida Paulista',
    numero: '1000',
    bairro: 'Bela Vista',
    cidade: 'São Paulo',
    uf: 'SP',
    situacao: 'ATIVA',
  );

  final Map<String, DadosCnpj> empresas;
  final bool falhar;
  final consultas = <String>[];

  @override
  Future<DadosCnpj> buscar(String cnpj) async {
    consultas.add(cnpj);
    if (falhar) throw Exception('sem rede');
    return empresas[cnpj] ?? (throw const CnpjNaoEncontrado());
  }
}
