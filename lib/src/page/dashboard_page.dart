import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';

import '../../core/formatters/app_formatters.dart';
import '../../core/formatters/app_time.dart';
import '../../core/theme/app_brand.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/app_feedback.dart';
import '../../core/widgets/app_refresh.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/status_badge.dart';
import '../model/admin_dashboard.dart';
import '../model/admin_repository.dart';

/// Painel inicial depois do login. Ordem de leitura: como está o dia, o que
/// precisa do gestor agora e o que aconteceu por último. Cada número aparece
/// uma vez só.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, this.onNavigate, this.repository});
  final ValueChanged<String>? onNavigate;
  final AdminRepository? repository;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final AdminRepository _repository;
  AdminDashboard? _dashboard;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AdminRepository();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dashboard = await _repository.dashboard();
      if (mounted) setState(() => _dashboard = dashboard);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _navigate(String route) => widget.onNavigate?.call(route);

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppLoadingState(
        key: Key('dashboard-loading'),
        label: 'Carregando indicadores da empresa…',
        layout: AppSkeletonLayout.dashboard,
      );
    }
    if (_error != null || _dashboard == null) {
      return AppErrorState(
        key: const Key('dashboard-error'),
        message: _error ?? 'Dados indisponíveis',
        onRetry: _load,
      );
    }
    final dashboard = _dashboard!;
    return AppRefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        key: const Key('dashboard-content'),
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContent(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final setup = _Setup(
                onboarding: dashboard.onboarding,
                onNavigate: _navigate,
              );
              final pending = _Pending(
                dashboard: dashboard,
                onNavigate: _navigate,
              );
              final activity = _Activity(
                activities: dashboard.atividadeRecente,
                onNavigate: _navigate,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Header(dashboard: dashboard, onRefresh: _load),
                  if (!setup.complete) ...[
                    const SizedBox(height: AppSpacing.xl),
                    setup,
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  _Today(
                    dashboard: dashboard,
                    wide: wide,
                    onNavigate: _navigate,
                  ),
                  const SizedBox(height: AppSpacing.section),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: pending),
                        const SizedBox(width: AppSpacing.section),
                        Expanded(flex: 2, child: activity),
                      ],
                    )
                  else ...[
                    pending,
                    const SizedBox(height: AppSpacing.section),
                    activity,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.dashboard, required this.onRefresh});
  final AdminDashboard dashboard;
  final VoidCallback onRefresh;

  static const _weekdays = [
    'Segunda',
    'Terça',
    'Quarta',
    'Quinta',
    'Sexta',
    'Sábado',
    'Domingo',
  ];
  static const _months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  @override
  Widget build(BuildContext context) {
    final generated = dashboard.geradoEm;
    final local = generated == null ? null : AppTime.inSaoPaulo(generated);
    final subtitle = [
      if (local != null)
        '${_weekdays[local.weekday - 1]}, ${local.day} de '
            '${_months[local.month - 1]}',
      // O nome da empresa já está na barra do topo.
      if (generated != null) 'atualizado às ${AppFormatters.time(generated)}',
    ].where((part) => part.isNotEmpty).join(' · ');
    return AppPageHeader(
      title: 'Olá, ${dashboard.usuarioNome}',
      subtitle: subtitle.isEmpty ? null : subtitle,
      onRefresh: onRefresh,
    );
  }
}

/// O dia em uma faixa: dinheiro à esquerda, Terminais à direita.
class _Today extends StatelessWidget {
  const _Today({
    required this.dashboard,
    required this.wide,
    required this.onNavigate,
  });
  final AdminDashboard dashboard;
  final bool wide;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sales = _Sales(dashboard: dashboard, onNavigate: onNavigate);
    final terminals = _Terminals(
      summary: dashboard.terminais,
      onNavigate: onNavigate,
    );
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: wide
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 3, child: sales),
                  VerticalDivider(width: 1, color: scheme.outlineVariant),
                  Expanded(flex: 2, child: terminals),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                sales,
                Divider(height: 1, color: scheme.outlineVariant),
                terminals,
              ],
            ),
    );
  }
}

class _Sales extends StatelessWidget {
  const _Sales({required this.dashboard, required this.onNavigate});
  final AdminDashboard dashboard;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mobile = AppBreakpoints.isMobile(context);
    final hoje = dashboard.vendasHoje;
    final vendas = hoje.quantidadeVendas;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    Widget figure(Key key, String value, String label) => Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(label, style: muted),
      ],
    );
    return InkWell(
      key: const Key('kpi-revenue'),
      onTap: () => onNavigate('/vendas'),
      child: Padding(
        padding: EdgeInsets.all(mobile ? AppSpacing.lg : AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    'Vendas de hoje',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: AppBrand.orangeSweep,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                const Spacer(),
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                AppFormatters.currencyText(hoje.faturamento.persistence),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Text('faturados até agora', style: muted),
            const SizedBox(height: AppSpacing.xl),
            Wrap(
              spacing: AppSpacing.xxl,
              runSpacing: AppSpacing.md,
              children: [
                figure(
                  const Key('kpi-sales'),
                  '$vendas',
                  vendas == 1 ? 'venda' : 'vendas',
                ),
                figure(
                  const Key('kpi-ticket'),
                  AppFormatters.currencyText(hoje.ticketMedio.persistence),
                  'ticket médio',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Um segmento por Terminal: dá para ver de relance quantos estão no ar.
class _Terminals extends StatelessWidget {
  const _Terminals({required this.summary, required this.onNavigate});
  final AdminTerminalSummary summary;
  final ValueChanged<String> onNavigate;

  static const _maxSegments = 24;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppThemeColors.of(context);
    final mobile = AppBreakpoints.isMobile(context);
    final total = summary.total;
    final online = summary.online.clamp(0, total);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    Widget bar() {
      final segments = total <= _maxSegments;
      if (!segments) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: online / total,
            minHeight: 10,
            color: colors.success,
            backgroundColor: colors.offline.withValues(alpha: .35),
          ),
        );
      }
      return Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                  color: i < online
                      ? colors.success
                      : colors.offline.withValues(alpha: .35),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
          ],
        ],
      );
    }

    return InkWell(
      key: const Key('kpi-terminals'),
      onTap: () => onNavigate('/terminais'),
      child: Padding(
        padding: EdgeInsets.all(mobile ? AppSpacing.lg : AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Terminais', style: theme.textTheme.titleMedium),
                const Spacer(),
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (total == 0) ...[
              Text('Nenhum Terminal ainda', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Cadastre e pareie o primeiro Terminal para começar a vender.',
                style: muted,
              ),
            ] else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$online',
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      'de $total online',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              bar(),
              const SizedBox(height: AppSpacing.md),
              Text(
                summary.offline == 0
                    ? 'Todos no ar'
                    : summary.offline == 1
                    ? '1 offline agora'
                    : '${summary.offline} offline agora',
                style: muted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Só o que pede ação do gestor. Vazio quer dizer que está tudo em ordem.
class _Pending extends StatelessWidget {
  const _Pending({required this.dashboard, required this.onNavigate});
  final AdminDashboard dashboard;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final alertas = dashboard.alertas;
    final estoque = dashboard.estoque;
    final baixo = estoque.produtosBaixoEstoque ?? 0;
    final pagamentos = dashboard.pagamentos.precisamAtencao;
    final offline = dashboard.terminais.offline;
    String plural(int n, String um, String varios) =>
        n == 1 ? '1 $um' : '$n $varios';

    final items = <_PendingItem>[
      if (alertas.critical > 0)
        _PendingItem(
          key: const Key('kpi-alerts'),
          icon: Icons.notification_important_outlined,
          title: plural(alertas.critical, 'alerta crítico', 'alertas críticos'),
          meta: alertas.ativos > alertas.critical
              ? '${alertas.ativos} alertas ativos no total'
              : 'Resolva para não perder vendas',
          tone: AppStatusTone.critical,
          route: '/alertas',
        )
      else if (alertas.ativos > 0)
        _PendingItem(
          key: const Key('kpi-alerts'),
          icon: Icons.notifications_none_outlined,
          title: plural(alertas.ativos, 'alerta ativo', 'alertas ativos'),
          meta: 'Nenhum crítico',
          tone: AppStatusTone.warning,
          route: '/alertas',
        ),
      if (offline > 0)
        _PendingItem(
          key: const Key('pending-offline'),
          icon: Icons.desktop_access_disabled_outlined,
          title: plural(offline, 'Terminal offline', 'Terminais offline'),
          meta: 'Sem vendas enquanto estiver fora do ar',
          tone: AppStatusTone.warning,
          route: '/terminais',
        ),
      if (pagamentos > 0)
        _PendingItem(
          key: const Key('kpi-payments'),
          icon: Icons.credit_card_off_outlined,
          title: plural(
            pagamentos,
            'pagamento aguardando ação',
            'pagamentos aguardando ação',
          ),
          meta: 'Confira e conclua ou estorne',
          tone: AppStatusTone.warning,
          route: '/pagamentos',
        ),
      if (!estoque.regraConfigurada)
        const _PendingItem(
          key: Key('kpi-stock'),
          icon: Icons.inventory_outlined,
          title: 'Defina o estoque mínimo',
          meta: 'Para avisarmos quando um produto estiver acabando',
          tone: AppStatusTone.info,
          route: '/estoque',
        )
      else if (baixo > 0)
        _PendingItem(
          key: const Key('kpi-stock'),
          icon: Icons.inventory_outlined,
          title: plural(
            baixo,
            'produto abaixo do mínimo',
            'produtos abaixo do mínimo',
          ),
          meta: 'Reponha antes que acabe nas prateleiras',
          tone: AppStatusTone.warning,
          route: '/estoque',
        ),
    ];

    return Column(
      key: const Key('pending'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionTitle(
          'Precisa de você',
          trailing: items.isEmpty
              ? null
              : AppStatusBadge(
                  label: '${items.length}',
                  tone: items.any((i) => i.tone == AppStatusTone.critical)
                      ? AppStatusTone.critical
                      : AppStatusTone.warning,
                ),
        ),
        if (items.isEmpty)
          const _AllClear()
        else
          for (final (i, item) in items.indexed)
            AppListRow(
              key: item.key,
              entranceIndex: i,
              leading: _ToneWell(icon: item.icon, tone: item.tone),
              title: item.title,
              meta: item.meta,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onNavigate(item.route),
            ),
      ],
    );
  }
}

class _PendingItem {
  const _PendingItem({
    required this.key,
    required this.icon,
    required this.title,
    required this.meta,
    required this.tone,
    required this.route,
  });
  final Key key;
  final IconData icon;
  final String title;
  final String meta;
  final AppStatusTone tone;
  final String route;
}

class _ToneWell extends StatelessWidget {
  const _ToneWell({required this.icon, required this.tone});
  final IconData icon;
  final AppStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = appToneColors(context, tone);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Icon(icon, size: 22, color: foreground),
    );
  }
}

class _AllClear extends StatelessWidget {
  const _AllClear();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppThemeColors.of(context);
    return Container(
      key: const Key('pending-empty'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.successSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: colors.success),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tudo em ordem',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.success,
                  ),
                ),
                Text(
                  'Nenhum alerta, pagamento ou estoque pedindo atenção.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.success,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Faixa de configuração inicial: só aparece enquanto falta algum passo e
/// lista apenas o que falta.
class _Setup extends StatelessWidget {
  const _Setup({required this.onboarding, required this.onNavigate});
  final AdminOnboardingStatus onboarding;
  final ValueChanged<String> onNavigate;

  List<(String, bool, String)> get _steps => [
    ('Cadastrar a empresa', onboarding.empresaCadastrada, '/onboarding'),
    (
      'Cadastrar um condomínio',
      onboarding.condominioCadastrado,
      '/condominios',
    ),
    ('Ativar um Terminal', onboarding.terminalAtivado, '/terminais'),
    (
      'Vincular o Mercado Pago',
      onboarding.mercadoPagoVinculado,
      '/mercado-pago',
    ),
    ('Vincular a Point', onboarding.pointVinculada, '/terminais'),
    ('Cadastrar produtos', onboarding.produtosCadastrados, '/produtos'),
    (
      'Levar produtos ao condomínio',
      onboarding.produtosAssociadosCondominio,
      '/produtos',
    ),
  ];

  bool get complete => _steps.every((step) => step.$2);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppThemeColors.of(context);
    final steps = _steps;
    final done = steps.where((step) => step.$2).length;
    final missing = steps.where((step) => !step.$2).toList();
    return Container(
      key: const Key('onboarding-checklist'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.rocket_launch_outlined, color: colors.onPrimarySoft),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  missing.length == 1
                      ? 'Falta 1 passo para o mercado rodar sozinho'
                      : 'Faltam ${missing.length} passos para o mercado '
                            'rodar sozinho',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.onPrimarySoft,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                '$done de ${steps.length}',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onPrimarySoft,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppProgressBar(value: done / steps.length),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final (label, _, route) in missing)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: Text(label),
                  onPressed: () => onNavigate(route),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity({required this.activities, required this.onNavigate});
  final List<AdminActivity> activities;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      key: const Key('recent-activity'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionTitle('Atividade recente'),
        if (activities.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Text(
              'Cadastros, entradas de nota e mudanças de configuração '
              'aparecem aqui.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final (i, activity) in activities.indexed)
            AppListRow(
              entranceIndex: i,
              dense: true,
              leading: SizedBox(
                width: 44,
                child: Text(
                  _time(activity.ocorridoEm),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              title: activity.titulo,
              meta: activity.descricao,
              onTap: () => onNavigate(activity.destino),
            ),
      ],
    );
  }

  static String _time(DateTime? value) {
    if (value == null) return '--:--';
    final local = AppTime.inSaoPaulo(value);
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }
}
