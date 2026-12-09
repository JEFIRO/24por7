import 'package:flutter/material.dart';

import '../../core/widgets/app_refresh.dart';
import '../../core/formatters/app_formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/async_state.dart';
import '../model/estoque.dart';
import '../model/estoque_repository.dart';
import 'paged_list.dart';

/// Trilha de movimentações do estoque central ou, com [condominioId], do
/// mercado de um Condomínio. É uma aba da tela de Estoque.
class MovimentacaoEstoquePage extends StatefulWidget {
  const MovimentacaoEstoquePage({
    super.key,
    this.repository,
    this.condominioId,
    this.header,
  });
  final EstoqueRepository? repository;
  final String? condominioId;
  final Widget? header;
  @override
  State<MovimentacaoEstoquePage> createState() =>
      _MovimentacaoEstoquePageState();
}

class _MovimentacaoEstoquePageState extends State<MovimentacaoEstoquePage> {
  late final EstoqueRepository repository;
  late final PagedList<MovimentoEstoque> _lista;
  // A trilha só traz o id do produto; o nome vem do catálogo.
  Map<String, String> _nomes = const {};
  String? _filtro;

  /// Cada filtro junta os tipos que o gestor entende como uma coisa só.
  static const _filtros = <String?, (String, List<String>)>{
    null: ('Todas', []),
    'entradas': ('Entradas', ['ENTRADA', 'CARGA_INICIAL_IMPORTACAO']),
    'saidas': ('Saídas', ['SAIDA']),
    'ajustes': ('Ajustes', ['AJUSTE', 'AJUSTE_INVENTARIO']),
    'transferencias': (
      'Transferências',
      ['SAIDA_TRANSFERENCIA', 'ENTRADA_TRANSFERENCIA'],
    ),
    'vendas': (
      'Vendas',
      ['VENDA', 'RESERVA', 'LIBERACAO_RESERVA', 'CANCELAMENTO'],
    ),
  };

  @override
  void initState() {
    super.initState();
    repository = widget.repository ?? EstoqueRepository();
    _lista = PagedList(
      (page, size) => repository.movimentosPagina(
        condominioId: widget.condominioId,
        page: page,
        size: size,
        tipos: _filtros[_filtro]!.$2,
      ),
    )..addListener(_atualizar);
    _lista.reload();
    _carregarNomes();
  }

  @override
  void dispose() {
    _lista.dispose();
    super.dispose();
  }

  void _atualizar() => setState(() {});

  Future<void> _carregarNomes() async {
    final catalogo = await repository.catalogo();
    if (!mounted) return;
    setState(
      () => _nomes = {
        for (final entry in catalogo.entries) entry.key: entry.value.nome,
      },
    );
  }

  void _filtrar(String? filtro) {
    if (filtro == _filtro) return;
    _filtro = filtro;
    _lista.reload();
  }

  String _produto(MovimentoEstoque m) =>
      _nomes[m.produtoId] ?? 'Produto não encontrado';

  @override
  Widget build(BuildContext context) {
    final mobile = AppBreakpoints.isMobile(context);
    final items = _lista.items;
    Widget? estado;
    if (_lista.loading && items.isEmpty) {
      estado = const AppLoadingState(
        label: 'Carregando movimentações…',
        inline: true,
      );
    } else if (_lista.error != null) {
      estado = AppErrorState(message: _lista.error!, onRetry: _lista.reload);
    } else if (items.isEmpty) {
      estado = _filtro == null
          ? const AppEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Nenhuma movimentação neste local',
              message:
                  'Entradas, saídas, ajustes, transferências e vendas aparecem aqui.',
            )
          : AppEmptyState(
              icon: Icons.filter_alt_off_outlined,
              title: 'Nenhuma movimentação deste tipo',
              message: 'Escolha "Todas" para ver a trilha completa.',
            );
    } else if (!mobile) {
      estado = Column(
        children: [
          _table(context, items),
          PagedListFooter(list: _lista, noun: 'movimentações'),
        ],
      );
    }
    // O histórico só cresce: vem do servidor em páginas e, no celular, as
    // linhas são construídas sob demanda (SliverList.builder).
    final lista = estado == null;
    const gutter = AppSpacing.lg;
    return AppRefreshIndicator(
      onRefresh: _lista.reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => pagedScrollNotification(n, _lista),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: AppContent(
                padding: lista
                    ? const EdgeInsets.fromLTRB(gutter, gutter, gutter, 0)
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ?widget.header,
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final entry in _filtros.entries)
                          ChoiceChip(
                            label: Text(entry.value.$1),
                            selected: _filtro == entry.key,
                            onSelected: (_) => _filtrar(entry.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Trilha imutável: nada aqui pode ser editado.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (!lista) ...[estado, const SizedBox(height: 88)],
                  ],
                ),
              ),
            ),
            if (lista) ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: gutter),
                sliver: SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final m = items[i];
                    return AppListRow(
                      title: _produto(m),
                      meta:
                          '${movimentoTipoLabel(m.tipo)} · ${AppFormatters.dateTime(m.createdAt)} · ${m.responsavel ?? 'Sistema'}\n'
                          '${m.motivo ?? 'Sem motivo'}',
                      trailing: MovimentoQuantidade(m.quantidade.friendly, m),
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 88),
                sliver: SliverToBoxAdapter(
                  child: PagedListFooter(list: _lista, noun: 'movimentações'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _table(BuildContext context, List<MovimentoEstoque> items) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return AppTable(
      columns: const [
        DataColumn(label: Text('Data e hora')),
        DataColumn(label: Text('Produto')),
        DataColumn(label: Text('Tipo')),
        DataColumn(label: Text('Quantidade'), numeric: true),
        DataColumn(label: Text('Saldo após'), numeric: true),
        DataColumn(label: Text('Motivo')),
        DataColumn(label: Text('Responsável')),
      ],
      rows: [
        for (final m in items)
          DataRow(
            cells: [
              DataCell(
                Text(
                  AppFormatters.dateTime(m.createdAt),
                  style: tabularFigures,
                ),
              ),
              DataCell(Text(_produto(m))),
              DataCell(Text(movimentoTipoLabel(m.tipo))),
              DataCell(MovimentoQuantidade(m.quantidade.friendly, m)),
              DataCell(Text(m.saldoPosterior.friendly, style: tabularFigures)),
              DataCell(
                Text(
                  m.motivo ?? 'Sem motivo',
                  style: m.motivo == null ? TextStyle(color: muted) : null,
                ),
              ),
              DataCell(Text(m.responsavel ?? 'Sistema')),
            ],
          ),
      ],
    );
  }
}

/// Rótulo do tipo de movimentação, como aparece para o operador.
String movimentoTipoLabel(String tipo) => switch (tipo) {
  'ENTRADA' => 'Entrada',
  'SAIDA' => 'Saída',
  'AJUSTE' => 'Ajuste',
  'VENDA' => 'Venda',
  'RESERVA' => 'Reserva',
  'LIBERACAO_RESERVA' => 'Reserva liberada',
  'CANCELAMENTO' => 'Venda cancelada',
  'SAIDA_TRANSFERENCIA' => 'Transferência enviada',
  'ENTRADA_TRANSFERENCIA' => 'Transferência recebida',
  'AJUSTE_INVENTARIO' => 'Ajuste de inventário',
  'CARGA_INICIAL_IMPORTACAO' => 'Carga inicial',
  _ when tipo.startsWith('TRANSFERENCIA') => 'Transferência',
  _ => tipo.replaceAll('_', ' ').toLowerCase(),
};

/// Quantidade movimentada, com sinal e cor de entrada ou saída.
class MovimentoQuantidade extends StatelessWidget {
  const MovimentoQuantidade(this.text, this.movement, {super.key});
  final String text;
  final MovimentoEstoque movement;

  @override
  Widget build(BuildContext context) {
    final negative = movement.quantidade.isNegative;
    return Text(
      negative ? text : '+$text',
      style: tabularFigures.copyWith(
        fontWeight: FontWeight.w600,
        color: negative
            ? Theme.of(context).colorScheme.error
            : AppThemeColors.of(context).success,
      ),
    );
  }
}
