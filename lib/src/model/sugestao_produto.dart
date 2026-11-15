/// Status interno do grupo de sugestões; o morador nunca o vê.
enum StatusSugestao { pendente, vouColocar, descartada }

StatusSugestao statusSugestaoFromApi(String value) => switch (value) {
  'VOU_COLOCAR' => StatusSugestao.vouColocar,
  'DESCARTADA' => StatusSugestao.descartada,
  _ => StatusSugestao.pendente,
};

String statusSugestaoToApi(StatusSugestao status) => switch (status) {
  StatusSugestao.pendente => 'PENDENTE',
  StatusSugestao.vouColocar => 'VOU_COLOCAR',
  StatusSugestao.descartada => 'DESCARTADA',
};

/// Sugestões do mesmo nome (sem acento/caixa) num Condomínio. Não identifica
/// moradores: só a contagem.
class SugestaoProdutoGrupo {
  const SugestaoProdutoGrupo({
    required this.condominioId,
    required this.condominioNome,
    required this.nomeNormalizado,
    required this.nome,
    required this.moradores,
    required this.ultimaSugestaoEm,
    required this.status,
  });

  final String condominioId;
  final String condominioNome;
  final String nomeNormalizado;
  final String nome;
  final int moradores;
  final DateTime ultimaSugestaoEm;
  final StatusSugestao status;

  factory SugestaoProdutoGrupo.fromJson(Map<String, dynamic> json) =>
      SugestaoProdutoGrupo(
        condominioId: json['condominioId'].toString(),
        condominioNome: json['condominioNome']?.toString() ?? '',
        nomeNormalizado: json['nomeNormalizado'].toString(),
        nome: json['nome']?.toString() ?? json['nomeNormalizado'].toString(),
        moradores: (json['moradores'] as num?)?.toInt() ?? 0,
        ultimaSugestaoEm: DateTime.parse(
          json['ultimaSugestaoEm'].toString(),
        ).toLocal(),
        status: statusSugestaoFromApi(json['status'].toString()),
      );
}
