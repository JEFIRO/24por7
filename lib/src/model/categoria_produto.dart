import 'package:flutter/foundation.dart';

import 'api_client.dart';

/// Categoria de produto da Empresa, com a margem usada na entrada por NF-e.
class CategoriaProduto {
  const CategoriaProduto({
    required this.id,
    required this.nome,
    this.margemPercentual,
    this.ativo = true,
    this.totalProdutos = 0,
  });

  final String id;
  final String nome;

  /// Percentual sobre o custo de uma unidade; nulo é "sem margem".
  final double? margemPercentual;
  final bool ativo;
  final int totalProdutos;

  factory CategoriaProduto.fromJson(Map<String, dynamic> json) =>
      CategoriaProduto(
        id: json['id'].toString(),
        nome: json['nome']?.toString() ?? '',
        margemPercentual: (json['margemPercentual'] as num?)?.toDouble(),
        ativo: json['ativo'] != false,
        totalProdutos: (json['totalProdutos'] as num?)?.toInt() ?? 0,
      );

  /// Ex.: "30%" ou "12,5%".
  String? get margemTexto {
    final m = margemPercentual;
    if (m == null) return null;
    final texto = m == m.roundToDouble()
        ? m.toStringAsFixed(0)
        : m.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '');
    return '${texto.replaceAll('.', ',')}%';
  }
}

class CategoriasProduto {
  const CategoriasProduto({
    required this.categorias,
    required this.naoReduzirPreco,
  });
  final List<CategoriaProduto> categorias;

  /// Custo menor numa nova nota não baixa o preço já praticado.
  final bool naoReduzirPreco;

  List<CategoriaProduto> get ativas => [
    for (final c in categorias)
      if (c.ativo) c,
  ];

  factory CategoriasProduto.fromJson(Map<String, dynamic> json) =>
      CategoriasProduto(
        categorias: [
          for (final c in (json['categorias'] as List? ?? const []))
            CategoriaProduto.fromJson(Map<String, dynamic>.from(c as Map)),
        ],
        naoReduzirPreco: json['naoReduzirPreco'] != false,
      );
}

class CategoriaProdutoRepository {
  CategoriaProdutoRepository({ApiClient? client})
    : client = client ?? ApiClient.instance;
  final ApiClient client;

  static const _base = '/categorias-produto';

  /// Uma busca por sessão do app: os formulários abrem várias vezes.
  static Future<CategoriasProduto>? _cache;
  static ApiClient? _cacheClient;

  static CategoriasProduto? _fixas;

  static void invalidar() => _cache = null;

  /// Testes de tela: todas as buscas devolvem [dados], sem rede.
  @visibleForTesting
  static void usarNosTestes(CategoriasProduto? dados) => _fixas = dados;

  Future<CategoriasProduto> listar({bool atualizar = false}) {
    final fixas = _fixas;
    if (fixas != null) return Future.value(fixas);
    if (atualizar || _cache == null || !identical(_cacheClient, client)) {
      _cacheClient = client;
      _cache = client
          .get(_base)
          .then(
            (json) => CategoriasProduto.fromJson(
              Map<String, dynamic>.from(json as Map),
            ),
          );
      _cache!.catchError((Object _) {
        _cache = null;
        return const CategoriasProduto(categorias: [], naoReduzirPreco: true);
      });
    }
    return _cache!;
  }

  Future<CategoriaProduto> criar({
    required String nome,
    double? margemPercentual,
  }) async {
    final json = await client.post(_base, {
      'nome': nome,
      'margemPercentual': ?margemPercentual,
    });
    invalidar();
    return CategoriaProduto.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<CategoriaProduto> atualizar(
    String id, {
    String? nome,
    double? margemPercentual,
    bool semMargem = false,
    bool? ativo,
  }) async {
    final json = await client.put('$_base/$id', {
      'nome': ?nome,
      'margemPercentual': ?margemPercentual,
      if (semMargem) 'semMargem': true,
      'ativo': ?ativo,
    });
    invalidar();
    return CategoriaProduto.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<void> remover(String id) async {
    await client.delete('$_base/$id');
    invalidar();
  }

  Future<CategoriasProduto> definirNaoReduzirPreco(bool valor) async {
    final json = await client.put('$_base/regras', {'naoReduzirPreco': valor});
    invalidar();
    return CategoriasProduto.fromJson(Map<String, dynamic>.from(json as Map));
  }
}
