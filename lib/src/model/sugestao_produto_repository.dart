import 'api_client.dart';
import 'promocao.dart';
import 'sugestao_produto.dart';

class SugestaoProdutoRepository {
  SugestaoProdutoRepository({ApiClient? client})
    : client = client ?? ApiClient.instance;
  final ApiClient client;

  Future<List<SugestaoProdutoGrupo>> listar({
    String? condominioId,
    StatusSugestao? status,
  }) async {
    final data = await client.get(
      '/admin/sugestoes-produto',
      query: {
        'condominioId': condominioId,
        'status': status == null ? null : statusSugestaoToApi(status),
      },
    );
    return (data as List)
        .map((e) => SugestaoProdutoGrupo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> alterarStatus(
    SugestaoProdutoGrupo grupo,
    StatusSugestao status,
  ) => client.put('/admin/sugestoes-produto/status', {
    'condominioId': grupo.condominioId,
    'nomeNormalizado': grupo.nomeNormalizado,
    'status': statusSugestaoToApi(status),
  });

  Future<List<CondominioResumo>> condominios() async =>
      ((await client.get('/condominios')) as List)
          .map((e) => CondominioResumo.fromJson(e as Map<String, dynamic>))
          .where((e) => e.ativo)
          .toList();
}
