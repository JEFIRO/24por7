import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/app_refresh.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/status_badge.dart';
import '../model/api_client.dart';
import '../model/nota_fiscal_entrada.dart';
import '../model/nota_fiscal_entrada_repository.dart';

/// Validades dos lotes recebidos por NF-e. É uma aba da tela de Estoque.
class ValidadeLotePage extends StatefulWidget {
  const ValidadeLotePage({super.key, this.repository, this.header});
  final NotaFiscalEntradaRepository? repository;
  final Widget? header;

  @override
  State<ValidadeLotePage> createState() => _ValidadeLotePageState();
}

class _ValidadeLotePageState extends State<ValidadeLotePage> {
  late final NotaFiscalEntradaRepository _repository =
      widget.repository ?? NotaFiscalEntradaRepository();
  List<ValidadeLote> _lotes = const [];
  bool _loading = true;
  String? _error;
  int _dias = 60;
  bool _semEstoque = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final lotes = await _repository.validades(
        dias: _dias,
        semEstoque: _semEstoque,
      );
      if (mounted) setState(() => _lotes = lotes);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiException
              ? error.friendlyMessage
              : errorMessage(error),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static String _data(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  static String _qtd(num v) => v == v.roundToDouble()
      ? v.toInt().toString()
      : v
            .toStringAsFixed(3)
            .replaceAll(RegExp(r'0+$'), '')
            .replaceAll('.', ',');

  static AppStatusBadge _badge(ValidadeLote lote) {
    final d = lote.diasParaVencer;
    if (lote.vencido) {
      return AppStatusBadge(
        label: d == -1 ? 'Venceu ontem' : 'Vencido há ${-d} dias',
        tone: AppStatusTone.critical,
      );
    }
    final label = switch (d) {
      0 => 'Vence hoje',
      1 => 'Vence amanhã',
      _ => 'Vence em $d dias',
    };
    return AppStatusBadge(
      label: label,
      tone: lote.venceEmBreve ? AppStatusTone.warning : AppStatusTone.neutral,
    );
  }

  String _meta(ValidadeLote lote) => [
    'Lote ${lote.numeroLote} · validade ${_data(lote.dataValidade)}',
    [
      if (lote.quantidadeRecebida != null)
        'recebidos ${_qtd(lote.quantidadeRecebida!)} ${lote.unidadeMedida}',
      if (lote.notaNumero != null) 'NF-e ${lote.notaNumero}',
      ?lote.fornecedor,
    ].join(' · '),
    'Saldo no central: ${_qtd(lote.saldoCentral)} ${lote.unidadeMedida}',
  ].where((linha) => linha.isNotEmpty).join('\n');

  @override
  Widget build(BuildContext context) {
    final vencidos = _lotes.where((l) => l.vencido).length;
    final emBreve = _lotes.where((l) => l.venceEmBreve).length;
    return AppRefreshIndicator(
      onRefresh: _carregar,
      child: ListView(
        children: [
          AppContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ?widget.header,
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final (dias, label) in const [
                      (30, '30 dias'),
                      (60, '60 dias'),
                      (90, '90 dias'),
                      (365, '1 ano'),
                    ])
                      ChoiceChip(
                        key: ValueKey('validade-dias-$dias'),
                        label: Text(label),
                        selected: _dias == dias,
                        onSelected: (_) {
                          _dias = dias;
                          _carregar();
                        },
                      ),
                    FilterChip(
                      label: const Text('Incluir sem estoque'),
                      selected: _semEstoque,
                      onSelected: (v) {
                        _semEstoque = v;
                        _carregar();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Lotes informados pelo fornecedor na NF-e. A quantidade é a '
                  'recebida em cada lote; o saldo é o do produto no central.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (_loading)
                  const AppLoadingState(
                    label: 'Carregando validades…',
                    inline: true,
                  )
                else if (_error != null)
                  AppErrorState(message: _error!, onRetry: _carregar)
                else if (_lotes.isEmpty)
                  const AppEmptyState(
                    icon: Icons.event_available_outlined,
                    title: 'Nenhum lote perto de vencer',
                    message:
                        'Os lotes aparecem aqui quando a NF-e do fornecedor '
                        'traz lote e validade e a entrada é confirmada.',
                  )
                else ...[
                  if (vencidos > 0 || emBreve > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          if (vencidos > 0)
                            AppStatusBadge(
                              label: vencidos == 1
                                  ? '1 lote vencido'
                                  : '$vencidos lotes vencidos',
                              tone: AppStatusTone.critical,
                            ),
                          if (emBreve > 0)
                            AppStatusBadge(
                              label: emBreve == 1
                                  ? '1 vence em até 30 dias'
                                  : '$emBreve vencem em até 30 dias',
                              tone: AppStatusTone.warning,
                            ),
                        ],
                      ),
                    ),
                  for (final (i, lote) in _lotes.indexed)
                    AppListRow(
                      key: ValueKey('validade-${lote.produtoId}-$i'),
                      entranceIndex: i,
                      title: lote.produtoNome,
                      meta: _meta(lote),
                      metaMaxLines: 3,
                      trailing: _badge(lote),
                    ),
                ],
                const SizedBox(height: 88),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
