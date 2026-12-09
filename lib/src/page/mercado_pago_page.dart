import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/widgets/app_refresh.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/status_badge.dart';
import '../model/mercado_pago_repository.dart';
import '../model/operational_repository.dart';
import 'point_dialogs.dart';

class MercadoPagoPage extends StatefulWidget {
  const MercadoPagoPage({
    super.key,
    this.repository,
    this.operationalRepository,
  });

  final MercadoPagoRepository? repository;
  final OperationalRepository? operationalRepository;

  @override
  State<MercadoPagoPage> createState() => _MercadoPagoPageState();
}

class _MercadoPagoPageState extends State<MercadoPagoPage>
    with WidgetsBindingObserver {
  late final MercadoPagoRepository _repository =
      widget.repository ?? MercadoPagoRepository();
  late final OperationalRepository _operationalRepository =
      widget.operationalRepository ?? OperationalRepository();
  MercadoPagoSetup? _setup;
  List<MercadoPagoPoint> _points = const [];
  List<TerminalAdmin> _terminals = const [];
  bool _loading = true;
  bool _working = false;
  String? _error;

  /// Ligado ao abrir a autorização no navegador: ao voltar ao app, atualiza.
  bool _aguardandoOauth = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_aguardandoOauth) return;
    _aguardandoOauth = false;
    _voltouDoMercadoPago();
  }

  Future<void> _voltouDoMercadoPago() async {
    await _load();
    if (!mounted || _setup == null) return;
    String? falha;
    try {
      falha = await _repository.resultadoOauth();
    } catch (_) {
      // Sem o resultado, a tela atualizada já mostra se a conta vinculou.
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (falha != null) {
      messenger.showSnackBar(SnackBar(content: Text(falha)));
    } else if (_setup!.contaVinculada) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Conta Mercado Pago vinculada.')),
      );
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final setup = await _repository.status();
      final terminals = await _operationalRepository.terminais();
      final points = setup.contaVinculada
          ? await _repository.points()
          : <MercadoPagoPoint>[];
      if (!mounted) return;
      setState(() {
        _setup = setup;
        _terminals = terminals;
        _points = points;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _oauth() async {
    setState(() => _working = true);
    try {
      final uri = await _repository.oauthUrl();
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) throw Exception('Não foi possível abrir o Mercado Pago');
      _aguardandoOauth = true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  /// Roda uma ação de vínculo, recarrega a tela e avisa o resultado.
  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _working = true);
    try {
      await action();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(success)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  List<MercadoPagoPoint> get _available =>
      _points.where((point) => !point.vinculado).toList();

  Future<void> _linkPoint(TerminalAdmin terminal) async {
    final pointId = await escolherPoint(
      context,
      terminalNome: terminal.nome,
      disponiveis: _available,
    );
    if (pointId == null) return;
    await _run(
      () => _repository.vincular(terminal.id, pointId),
      'Point vinculada.',
    );
  }

  Future<void> _unlinkPoint(TerminalAdmin terminal) async {
    final confirmed = await confirmarDesvincularPoint(
      context,
      pointLabel: _pointLabel(terminal.mercadoPagoTerminalId!),
      terminalNome: terminal.nome,
    );
    if (!confirmed) return;
    await _run(
      () => _repository.desvincular(terminal.id),
      'Point desvinculada.',
    );
  }

  Future<void> _unlinkAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Desvincular conta Mercado Pago?'),
        content: const Text(
          'Os Terminais deixam de receber pagamentos pela maquininha e todas as Points são desvinculadas. Você pode vincular uma conta de novo depois.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Desvincular'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      await _repository.desvincularConta();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Conta Mercado Pago desvinculada.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  @override
  Widget build(BuildContext context) => _loading
      ? const AppLoadingState(
          label: 'Consultando configuração…',
          layout: AppSkeletonLayout.detail,
        )
      : _error != null
      ? AppErrorState(message: _error!, onRetry: _load)
      : AppRefreshIndicator(
          onRefresh: _load,
          child: ListView(children: [AppContent(child: _content())]),
        );

  String _pointLabel(String pointId) {
    for (final point in _points) {
      if (point.id == pointId) return point.label;
    }
    return 'Point $pointId';
  }

  Widget _content() {
    final setup = _setup!;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final available = _available;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppPageHeader(
          title: 'Mercado Pago',
          subtitle: 'Receba com cartão pela maquininha Point de cada Terminal.',
          onRefresh: _load,
          refreshing: _loading || _working,
        ),
        const SizedBox(height: AppSpacing.xl),
        if (!setup.contaVinculada)
          AppEmptyState(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Vincule a conta para habilitar pagamentos',
            message:
                'Você será levado ao Mercado Pago para autorizar. Ao voltar, esta tela se atualiza sozinha.',
            action: FilledButton(
              onPressed: _working ? null : _oauth,
              child: const Text('Vincular conta'),
            ),
          )
        else ...[
          AppListRow(
            leading: const AppIconWell(Icons.account_balance_wallet_outlined),
            title: 'Conta Mercado Pago',
            meta: 'Os pagamentos de todos os Terminais caem nesta conta.',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppStatusBadge(
                  label: 'Vinculada',
                  tone: AppStatusTone.success,
                ),
                const SizedBox(width: AppSpacing.sm),
                TextButton.icon(
                  onPressed: _working ? null : _unlinkAccount,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  icon: const Icon(Icons.link_off, size: 18),
                  label: const Text('Desvincular'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          AppSectionTitle(
            'Terminais',
            subtitle: _terminals.isEmpty
                ? null
                : '${setup.quantidadeMaquininhasVinculadas} de ${_terminals.length} com Point. Cada Terminal recebe por uma Point.',
          ),
          if (_terminals.isEmpty)
            Text(
              'Nenhum Terminal cadastrado. Cadastre em Condomínios e Terminais e volte aqui para escolher a Point.',
              style: muted,
            )
          else
            for (final terminal in _terminals)
              _terminalRow(terminal, available),
          if (_points.isEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            const AppBanner(
              tone: AppStatusTone.warning,
              message:
                  'O Mercado Pago não retornou nenhuma Point nesta conta. Confirme se a maquininha está cadastrada na conta vinculada e atualize.',
            ),
          ] else if (available.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxl),
            const AppSectionTitle(
              'Points livres',
              subtitle: 'Estão na conta, mas ainda sem Terminal.',
            ),
            for (final point in available)
              AppListRow(
                leading: const AppIconWell(Icons.point_of_sale_outlined),
                title: point.label,
                meta: point.store == null ? null : 'Loja ${point.store}',
                trailing: const AppStatusBadge(
                  label: 'Livre',
                  tone: AppStatusTone.info,
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget _terminalRow(
    TerminalAdmin terminal,
    List<MercadoPagoPoint> available,
  ) {
    final pointId = terminal.mercadoPagoTerminalId;
    final Widget action;
    if (pointId != null) {
      action = IconButton(
        tooltip: 'Desvincular Point',
        color: Theme.of(context).colorScheme.error,
        onPressed: _working ? null : () => _unlinkPoint(terminal),
        icon: const Icon(Icons.link_off),
      );
    } else {
      action = TextButton.icon(
        onPressed: _working || available.isEmpty
            ? null
            : () => _linkPoint(terminal),
        icon: const Icon(Icons.link, size: 18),
        label: const Text('Vincular Point'),
      );
    }
    return AppListRow(
      leading: AppIconWell(
        pointId != null ? Icons.point_of_sale : Icons.point_of_sale_outlined,
      ),
      title: terminal.nome,
      meta: pointId != null
          ? _pointLabel(pointId)
          : available.isEmpty
          ? 'Nenhuma Point livre na conta'
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (pointId == null)
            const AppStatusBadge(
              label: 'Sem Point',
              tone: AppStatusTone.warning,
            ),
          action,
        ],
      ),
    );
  }
}
