/// NF-e de entrada lida do XML do fornecedor, em revisão ou já importada.
class NotaFiscalEntrada {
  const NotaFiscalEntrada({
    required this.id,
    required this.chave,
    required this.numero,
    required this.serie,
    required this.emitenteCnpj,
    required this.emitenteNome,
    required this.valorTotal,
    required this.status,
    required this.totalPendentes,
    required this.totalAvisos,
    required this.podeConfirmar,
    required this.produtosCriados,
    required this.entradasLancadas,
    required this.itens,
    this.dataEmissao,
    this.naoReduzirPreco = true,
  });

  final String id;
  final String chave;
  final String numero;
  final String serie;
  final String emitenteCnpj;
  final String emitenteNome;
  final num valorTotal;
  final String status;
  final int totalPendentes;
  final int totalAvisos;
  final bool podeConfirmar;
  final int produtosCriados;
  final int entradasLancadas;
  final List<NotaFiscalItem> itens;
  final DateTime? dataEmissao;

  /// Regra da Empresa: custo menor não baixa o preço do produto.
  final bool naoReduzirPreco;

  bool get concluida => status == 'CONCLUIDA';

  factory NotaFiscalEntrada.fromJson(Map<String, dynamic> json) =>
      NotaFiscalEntrada(
        id: json['id'].toString(),
        chave: json['chave']?.toString() ?? '',
        numero: json['numero']?.toString() ?? '',
        serie: json['serie']?.toString() ?? '',
        emitenteCnpj: json['emitenteCnpj']?.toString() ?? '',
        emitenteNome: json['emitenteNome']?.toString() ?? '',
        valorTotal: _num(json['valorTotal']),
        status: json['status']?.toString() ?? '',
        totalPendentes: (json['totalPendentes'] as num?)?.toInt() ?? 0,
        totalAvisos: (json['totalAvisos'] as num?)?.toInt() ?? 0,
        podeConfirmar: json['podeConfirmar'] == true,
        produtosCriados: (json['produtosCriados'] as num?)?.toInt() ?? 0,
        entradasLancadas: (json['entradasLancadas'] as num?)?.toInt() ?? 0,
        dataEmissao: DateTime.tryParse(json['dataEmissao']?.toString() ?? ''),
        naoReduzirPreco: json['naoReduzirPreco'] != false,
        itens: ((json['itens'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => NotaFiscalItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class NotaFiscalItem {
  const NotaFiscalItem({
    required this.id,
    required this.numeroItem,
    required this.descricao,
    required this.unidadeComercial,
    required this.quantidade,
    required this.valorTotal,
    required this.acao,
    required this.unidadeMedida,
    required this.fatorConversao,
    required this.quantidadeEntrada,
    required this.custoUnitarioVenda,
    required this.status,
    this.ean,
    this.ncm,
    this.produtoId,
    this.produtoNome,
    this.nomeProduto,
    this.precoVenda,
    this.precoAtual,
    this.precoAutomatico = false,
    this.categoria,
    this.categoriaId,
    this.margemPercentual,
    this.mensagem,
    this.embalagem = false,
    this.fatorConfirmado = false,
    this.fatorLembrado = false,
    this.lotes = const [],
  });

  final String id;
  final int numeroItem;
  final String descricao;
  final String unidadeComercial;
  final num quantidade;
  final num valorTotal;
  final String acao;
  final String unidadeMedida;
  final num fatorConversao;
  final num quantidadeEntrada;
  final num custoUnitarioVenda;
  final String status;
  final String? ean;
  final String? ncm;
  final String? produtoId;
  final String? produtoNome;
  final String? nomeProduto;
  final num? precoVenda;

  /// Preço do produto do catálogo quando a nota chegou (itens vinculados).
  final num? precoAtual;

  /// O preço veio da margem da categoria, não foi digitado.
  final bool precoAutomatico;
  final String? categoria;
  final String? categoriaId;
  final num? margemPercentual;
  final String? mensagem;

  /// Nota em caixa, fardo, pacote...: pede as unidades por embalagem.
  final bool embalagem;

  /// Unidades por embalagem já informadas (na revisão ou pela memória).
  final bool fatorConfirmado;

  /// O fator veio da última nota deste fornecedor com o mesmo produto.
  final bool fatorLembrado;

  /// Lotes informados pelo fornecedor, da validade mais próxima à mais distante.
  final List<LoteNotaFiscal> lotes;

  bool get criar => acao == 'CRIAR';

  factory NotaFiscalItem.fromJson(Map<String, dynamic> json) => NotaFiscalItem(
    id: json['id'].toString(),
    numeroItem: (json['numeroItem'] as num?)?.toInt() ?? 0,
    descricao: json['descricao']?.toString() ?? '',
    unidadeComercial: json['unidadeComercial']?.toString() ?? 'UN',
    quantidade: _num(json['quantidade']),
    valorTotal: _num(json['valorTotal']),
    acao: json['acao']?.toString() ?? 'CRIAR',
    unidadeMedida: json['unidadeMedida']?.toString() ?? 'UN',
    fatorConversao: _num(json['fatorConversao'], 1),
    quantidadeEntrada: _num(json['quantidadeEntrada']),
    custoUnitarioVenda: _num(json['custoUnitarioVenda']),
    status: json['status']?.toString() ?? 'PENDENTE',
    ean: json['ean']?.toString(),
    ncm: json['ncm']?.toString(),
    produtoId: json['produtoId']?.toString(),
    produtoNome: json['produtoNome']?.toString(),
    nomeProduto: json['nomeProduto']?.toString(),
    precoVenda: json['precoVenda'] == null ? null : _num(json['precoVenda']),
    precoAtual: json['precoAtual'] == null ? null : _num(json['precoAtual']),
    precoAutomatico: json['precoAutomatico'] == true,
    categoria: json['categoria']?.toString(),
    categoriaId: json['categoriaId']?.toString(),
    margemPercentual: json['margemPercentual'] == null
        ? null
        : _num(json['margemPercentual']),
    mensagem: json['mensagem']?.toString(),
    embalagem: json['embalagem'] == true,
    fatorConfirmado: json['fatorConfirmado'] == true,
    fatorLembrado: json['fatorLembrado'] == true,
    lotes: ((json['lotes'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => LoteNotaFiscal.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

/// O que a chave de 44 dígitos do DANFE revela antes de ter o XML.
class ChaveAcessoNfe {
  const ChaveAcessoNfe({
    required this.chave,
    required this.emitenteCnpj,
    required this.serie,
    required this.numero,
    required this.sefazDisponivel,
    required this.mensagem,
    this.notaId,
    this.status,
  });

  final String chave;
  final String emitenteCnpj;
  final String serie;
  final String numero;
  final bool sefazDisponivel;
  final String mensagem;
  final String? notaId;
  final String? status;

  factory ChaveAcessoNfe.fromJson(Map<String, dynamic> json) => ChaveAcessoNfe(
    chave: json['chave']?.toString() ?? '',
    emitenteCnpj: json['emitenteCnpj']?.toString() ?? '',
    serie: json['serie']?.toString() ?? '',
    numero: json['numero']?.toString() ?? '',
    sefazDisponivel: json['sefazDisponivel'] == true,
    mensagem: json['mensagem']?.toString() ?? '',
    notaId: json['notaId']?.toString(),
    status: json['status']?.toString(),
  );
}

num _num(Object? value, [num fallback = 0]) =>
    value is num ? value : num.tryParse(value?.toString() ?? '') ?? fallback;

DateTime? _data(Object? value) =>
    value == null ? null : DateTime.tryParse(value.toString());

/// Lote de um item da NF-e (grupo rastro do XML).
class LoteNotaFiscal {
  const LoteNotaFiscal({
    required this.numeroLote,
    this.quantidade,
    this.quantidadeEntrada,
    this.dataFabricacao,
    this.dataValidade,
  });

  final String numeroLote;

  /// Na unidade da nota (ex.: caixas).
  final num? quantidade;

  /// Na unidade de venda, já com as unidades por embalagem.
  final num? quantidadeEntrada;
  final DateTime? dataFabricacao;
  final DateTime? dataValidade;

  factory LoteNotaFiscal.fromJson(Map<String, dynamic> json) => LoteNotaFiscal(
    numeroLote: json['numeroLote']?.toString() ?? '',
    quantidade: json['quantidade'] == null ? null : _num(json['quantidade']),
    quantidadeEntrada: json['quantidadeEntrada'] == null
        ? null
        : _num(json['quantidadeEntrada']),
    dataFabricacao: _data(json['dataFabricacao']),
    dataValidade: _data(json['dataValidade']),
  );
}

/// Lote recebido por NF-e e quanto falta para vencer.
class ValidadeLote {
  const ValidadeLote({
    required this.produtoId,
    required this.produtoNome,
    required this.numeroLote,
    required this.dataValidade,
    required this.diasParaVencer,
    required this.situacao,
    required this.unidadeMedida,
    required this.saldoCentral,
    this.quantidadeRecebida,
    this.notaNumero,
    this.fornecedor,
    this.recebidoEm,
  });

  final String produtoId;
  final String produtoNome;
  final String numeroLote;
  final DateTime dataValidade;
  final int diasParaVencer;

  /// VENCIDO, VENCE_EM_BREVE (até 30 dias) ou NO_PRAZO.
  final String situacao;
  final String unidadeMedida;
  final num saldoCentral;
  final num? quantidadeRecebida;
  final String? notaNumero;
  final String? fornecedor;
  final DateTime? recebidoEm;

  bool get vencido => situacao == 'VENCIDO';
  bool get venceEmBreve => situacao == 'VENCE_EM_BREVE';

  factory ValidadeLote.fromJson(Map<String, dynamic> json) => ValidadeLote(
    produtoId: json['produtoId']?.toString() ?? '',
    produtoNome: json['produtoNome']?.toString() ?? '',
    numeroLote: json['numeroLote']?.toString() ?? '',
    dataValidade: _data(json['dataValidade']) ?? DateTime(1970),
    diasParaVencer: (json['diasParaVencer'] as num?)?.toInt() ?? 0,
    situacao: json['situacao']?.toString() ?? 'NO_PRAZO',
    unidadeMedida: json['unidadeMedida']?.toString() ?? 'UN',
    saldoCentral: _num(json['saldoCentral']),
    quantidadeRecebida: json['quantidadeRecebida'] == null
        ? null
        : _num(json['quantidadeRecebida']),
    notaNumero: json['notaNumero']?.toString(),
    fornecedor: json['fornecedor']?.toString(),
    recebidoEm: _data(json['recebidoEm']),
  );
}
