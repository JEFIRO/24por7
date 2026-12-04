import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/app_refresh.dart';
import '../../core/formatters/app_formatters.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/status_badge.dart';
import '../model/decimal_value.dart';
import '../model/admin_history.dart';
import '../model/estoque.dart';
import '../model/estoque_repository.dart';
import '../model/produto.dart';
import '../model/produto_repository.dart';
import 'estoque_central_page.dart';
import 'movimentacao_estoque_page.dart';
import 'transferencia_estoque_page.dart';

/// Estoque de um produto: saldo no central e em cada Condomínio, o histórico
/// em todos os locais e as correções de saldo.
class EstoqueProdutoPage extends StatefulWidget {
  const EstoqueProdutoPage({
    super.key,
    required this.produtoId,
    required this.nome,
    this.central,
    this.repository,
  });
  final String produtoId;
  final String nome;

  /// Saldo central já conhecido por quem abriu a página.
  final EstoqueCentral? central;
  final EstoqueRepository? repository;

  @override
  State<EstoqueProdutoPage> createState() => _EstoqueProdutoPageState();
}

class _EstoqueProdutoPageState extends State<EstoqueProdutoPage> {
  static const _centralNome = 'Estoque central';
  // Movimentações mais recentes trazidas de cada local.
  static const _historicoPorLocal = 50;

  late final EstoqueRepository _repository;
  late EstoqueCentral? _central = widget.central;
  Produto? _produto;
  List<ProdutoCondominioDisponibilidade>? _condos;
  String? _condosErro;
  List<(MovimentoEstoque, String)>? _historico;
  String? _historicoErro;
  // Algum local tem mais movimentações do que as trazidas.
  bool _historicoCortado = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? EstoqueRepository();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _loading = true);
    final id = widget.produtoId;
    final condosFuture = _repository.saldosNosCondominios(id);
    // Só as movimentações deste produto, as mais recentes de cada local.
    Future<AdminPage<MovimentoEstoque>> trilha([String? condominioId]) =>
        _repository.movimentosPagina(
          condominioId: condominioId,
          produtoId: id,
          size: _historicoPorLocal,
        );
    final centralMovsFuture = trilha();
    // Os erros são tratados abaixo, quando cada future é aguardado.
    condosFuture.ignore();
    centralMovsFuture.ignore();

    final produto = await _repository.produto(id);
    EstoqueCentral? central = _central;
    try {
      central = await _repository.centralDoProduto(
        id,
        busca: central?.codigoInterno ?? produto?.codigoInterno ?? widget.nome,
      );
    } catch (_) {
      // Mantém o saldo recebido de quem abriu a página.
    }

    List<ProdutoCondominioDisponibilidade>? condos;
    String? condosErro;
    try {
      condos = (await condosFuture).where((c) => c.associado).toList();
    } catch (e) {
      condosErro = errorMessage(e);
    }

    List<(MovimentoEstoque, String)>? historico;
    String? historicoErro;
    var cortado = false;
    try {
      // A API lista a trilha por local, já filtrada pelo produto.
      final porCondominio = await Future.wait([
        for (final c in condos ?? const <ProdutoCondominioDisponibilidade>[])
          trilha(c.condominioId),
      ]);
      final central = await centralMovsFuture;
      cortado = [
        central,
        ...porCondominio,
      ].any((p) => p.totalElements > p.items.length);
      historico = [
        for (final m in central.items) (m, _centralNome),
        for (final (i, pagina) in porCondominio.indexed)
          for (final m in pagina.items) (m, condos![i].condominioNome),
      ]..sort((a, b) => b.$1.createdAt.compareTo(a.$1.createdAt));
    } catch (e) {
      historicoErro = errorMessage(e);
    }

    if (!mounted) return;
    setState(() {
      _produto = produto;
      _central = central;
      _condos = condos;
      _condosErro = condosErro;
      _historico = historico;
      _historicoErro = historicoErro;
      _historicoCortado = cortado;
      _loading = false;
    });
  }

  String get _unidade =>
      _central?.unidadeMedida ?? _produto?.unidadeMedida ?? '';

  DecimalValue? get _minimoCentral =>
      _central?.estoqueMinimo ?? _produto?.estoqueMinimoCentral;

  /// "Estoque baixo (mín. X)" quando [saldo] está abaixo de [minimo].
  String? _baixo(DecimalValue? saldo, DecimalValue? minimo) =>
      Produto.abaixoDoMinimo(saldo, minimo)
      ? 'Estoque baixo (mín. ${_qtd(minimo)})'
      : null;

  Widget _saldo(
    DecimalValue? saldo,
    DecimalValue? minimo, {
    bool semSaldo = false,
  }) {
    final theme = Theme.of(context);
    final baixo = semSaldo && _loading ? null : _baixo(saldo, minimo);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          semSaldo ? '—' : _qtd(saldo),
          style: tabularFigures.copyWith(
            fontWeight: FontWeight.w600,
            color: saldo?.isNegative == true ? theme.colorScheme.error : null,
          ),
        ),
        if (baixo != null)
          Text(
            baixo,
            style: theme.textTheme.bodySmall?.copyWith(
              color: appToneColors(context, AppStatusTone.warning).$2,
            ),
          ),
      ],
    );
  }

  String _qtd(DecimalValue? value) =>
      '${(value ?? DecimalValue.parse('0')).friendly} $_unidade'.trim();

  Future<void> _corrigir() async {
    final changed = await movimentarEstoqueCentral(
      context,
      _repository,
      item: _central,
    );
    if (changed && mounted) await _carregar();
  }

  Future<void> _abastecer({String? destino}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransferenciaFormPage(
          repository: _repository,
          destinoInicial: destino,
          itemInicial: _central,
        ),
      ),
    );
    if (mounted) await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final sku = _central?.codigoInterno ?? _produto?.codigoInterno;
    final ativo = _central?.ativo ?? _produto?.ativo ?? true;
    final central = _central;
    final mobile = AppBreakpoints.isMobile(context);
    final acoes = central == null
        ? null
        : Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton(
                onPressed: _corrigir,
                child: const Text('Corrigir saldo'),
              ),
              FilledButton(
                onPressed: _abastecer,
                child: const Text('Abastecer condomínio'),
              ),
            ],
          );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.nome, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pushNamed(context, '/produtos/${widget.produtoId}'),
            child: const Text('Abrir cadastro'),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: AppRefreshIndicator(
        onRefresh: _carregar,
        child: ListView(
          children: [
            AppContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (sku != null && sku.isNotEmpty)
                        Text('SKU $sku', style: muted),
                      ativo
                          ? const AppStatusBadge(
                              label: 'Ativo',
                              tone: AppStatusTone.success,
                            )
                          : const AppStatusBadge(label: 'Inativo'),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppSectionTitle(
                    'Saldo por local',
                    trailing: mobile ? null : acoes,
                  ),
                  // No celular os dois botões não cabem ao lado do título.
                  if (mobile && acoes != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    acoes,
                  ],
                  const SizedBox(height: AppSpacing.md),
                  AppListRow(
                    leading: const AppIconWell(Icons.warehouse_outlined),
                    title: _centralNome,
                    meta: central == null
                        ? (_loading
                              ? null
                              : 'Este produto ainda não entrou no central')
                        : (central.localizacao?.isNotEmpty == true
                              ? 'Localização ${central.localizacao}'
                              : 'Sem localização'),
                    trailing: _saldo(
                      central?.quantidade,
                      _minimoCentral,
                      semSaldo: central == null,
                    ),
                  ),
                  ..._condominios(muted),
                  const SizedBox(height: AppSpacing.xxl),
                  const AppSectionTitle(
                    'Histórico',
                    subtitle: 'Movimentações deste produto em todos os locais.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _historicoWidget(),
                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _condominios(TextStyle? muted) {
    final condos = _condos;
    if (condos == null) {
      return [
        if (_condosErro != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: AppBanner(
              tone: AppStatusTone.critical,
              message:
                  'Não foi possível carregar o saldo nos condomínios. $_condosErro',
              action: TextButton(
                onPressed: _carregar,
                child: const Text('Tentar novamente'),
              ),
            ),
          )
        else
          const AppLoadingState(
            label: 'Carregando saldo nos condomínios…',
            inline: true,
          ),
      ];
    }
    if (condos.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Text('Ainda não está em nenhum condomínio.', style: muted),
        ),
      ];
    }
    return [
      for (final c in condos)
        AppListRow(
          leading: const AppIconWell(Icons.apartment_outlined),
          title: c.condominioNome,
          trailing: _saldo(c.quantidade, _produto?.estoqueMinimoCondominio),
          onTap: _central == null
              ? null
              : () => _abastecer(destino: c.condominioId),
        ),
    ];
  }

  Widget _historicoWidget() {
    final historico = _historico;
    if (historico == null) {
      return _historicoErro != null
          ? AppErrorState(message: _historicoErro!, onRetry: _carregar)
          : const AppLoadingState(label: 'Carregando histórico…', inline: true);
    }
    if (historico.isEmpty) {
      return const AppEmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Nenhuma movimentação deste produto',
        message: 'Entradas, transferências, vendas e ajustes aparecem aqui.',
      );
    }
    final aviso = _historicoCortado
        ? Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              'Mostrando as $_historicoPorLocal movimentações mais recentes de '
              'cada local. A trilha completa fica na aba Histórico do Estoque.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : null;
    if (AppBreakpoints.isMobile(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (m, local) in historico)
            AppListRow(
              title: '${movimentoTipoLabel(m.tipo)} · $local',
              meta:
                  '${AppFormatters.dateTime(m.createdAt)} · ${m.responsavel ?? 'Sistema'}\n'
                  '${m.motivo ?? 'Sem motivo'}',
              trailing: MovimentoQuantidade(m.quantidade.friendly, m),
            ),
          ?aviso,
        ],
      );
    }
    final tabela = AppTable(
      columns: const [
        DataColumn(label: Text('Data e hora')),
        DataColumn(label: Text('Local')),
        DataColumn(label: Text('Tipo')),
        DataColumn(label: Text('Quantidade'), numeric: true),
        DataColumn(label: Text('Saldo após'), numeric: true),
        DataColumn(label: Text('Motivo')),
        DataColumn(label: Text('Responsável')),
      ],
      rows: [
        for (final (m, local) in historico)
          DataRow(
            cells: [
              DataCell(
                Text(
                  AppFormatters.dateTime(m.createdAt),
                  style: tabularFigures,
                ),
              ),
              DataCell(Text(local)),
              DataCell(Text(movimentoTipoLabel(m.tipo))),
              DataCell(MovimentoQuantidade(m.quantidade.friendly, m)),
              DataCell(Text(m.saldoPosterior.friendly, style: tabularFigures)),
              DataCell(Text(m.motivo ?? 'Sem motivo')),
              DataCell(Text(m.responsavel ?? 'Sistema')),
            ],
          ),
      ],
    );
    if (aviso == null) return tabela;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [tabela, aviso],
    );
  }
}
