import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/app_refresh.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/navigation/app_routes.dart';
import '../model/app_cliente_config.dart';
import '../model/link_entrada.dart';
import '../model/mercado_pago_repository.dart';
import '../model/operational_repository.dart';
import 'condominio_form_page.dart';
import 'point_dialogs.dart';
import 'terminal_form_page.dart';
import 'terminal_pairing.dart';

class CondominioTerminalPage extends StatefulWidget {
  const CondominioTerminalPage({
    super.key,
    this.repository,
    this.mercadoPagoRepository,
  });
  final OperationalRepository? repository;
  final MercadoPagoRepository? mercadoPagoRepository;

  @override
  State<CondominioTerminalPage> createState() => _CondominioTerminalPageState();
}

class _CondominioTerminalPageState extends State<CondominioTerminalPage> {
  late final OperationalRepository _repository;
  late final MercadoPagoRepository _mercadoPago;

  /// Sem conta ou se a consulta falhar, a lista só não mostra as Points.
  MercadoPagoResumo _resumoMp = MercadoPagoResumo.semConta;
  bool _loading = true;
  String? _error;
  List<CondominioAdmin> _condominios = const [];
  List<TerminalAdmin> _terminais = const [];
  String? _filter;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? OperationalRepository();
    _mercadoPago = widget.mercadoPagoRepository ?? MercadoPagoRepository();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final values = await Future.wait<dynamic>([
        _repository.condominios(),
        _repository.terminais(condominioId: _filter),
        _mercadoPago.resumo().catchError((_) => MercadoPagoResumo.semConta),
      ]);
      if (!mounted) return;
      setState(() {
        _condominios = values[0] as List<CondominioAdmin>;
        _terminais = values[1] as List<TerminalAdmin>;
        _resumoMp = values[2] as MercadoPagoResumo;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editCondominio([CondominioAdmin? current]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CondominioFormPage(repository: _repository, current: current),
      ),
    );
    if (changed == true) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              current == null
                  ? 'Condomínio cadastrado.'
                  : 'Condomínio atualizado.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _editTerminal([TerminalAdmin? current]) async {
    if (_condominios.isEmpty) return;
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TerminalFormPage(
          repository: _repository,
          // Na edição, o condomínio atual entra mesmo se estiver inativo.
          condominios: _condominios
              .where((item) => item.ativo || item.id == current?.condominioId)
              .toList(),
          initialCondominioId: current?.condominioId ?? _filter,
          current: current,
          mercadoPago: _mercadoPago,
          mercadoPagoResumo: _resumoMp,
        ),
      ),
    );
    if (changed == true) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              current == null ? 'Terminal cadastrado.' : 'Terminal atualizado.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _pointAction(
    Future<void> Function() action,
    String success,
  ) async {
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
    }
  }

  Future<void> _linkPoint(TerminalAdmin terminal) async {
    final pointId = await escolherPoint(
      context,
      terminalNome: terminal.nome,
      disponiveis: _resumoMp.disponiveis,
    );
    if (pointId == null) return;
    await _pointAction(
      () => _mercadoPago.vincular(terminal.id, pointId),
      'Point vinculada.',
    );
  }

  Future<void> _unlinkPoint(TerminalAdmin terminal) async {
    final confirmed = await confirmarDesvincularPoint(
      context,
      pointLabel: _resumoMp.rotulo(terminal.mercadoPagoTerminalId!),
      terminalNome: terminal.nome,
    );
    if (!confirmed) return;
    await _pointAction(
      () => _mercadoPago.desvincular(terminal.id),
      'Point desvinculada.',
    );
  }

  /// O que mostrar sobre a Point do Terminal, nas duas larguras.
  String _pointText(TerminalAdmin terminal) {
    final pointId = terminal.mercadoPagoTerminalId;
    if (pointId != null) return _resumoMp.rotulo(pointId);
    return _podeVincularPoint ? 'Sem Point (há Point livre)' : 'Sem Point';
  }

  bool get _podeVincularPoint =>
      _resumoMp.contaVinculada && _resumoMp.disponiveis.isNotEmpty;

  Future<void> _pairTerminal(TerminalAdmin terminal) async {
    final paired = await showTerminalPairingDialog(
      context,
      repository: _repository,
      terminal: terminal,
    );
    if (paired == true) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Terminal pareado. Ele será ativado em instantes.'),
          ),
        );
      }
    }
  }

  Future<void> _abrirLinkEntrada(CondominioAdmin item) async {
    // A tela do link abre no último Condomínio escolhido.
    await LinkEntradaSelecao.salvar(item.id);
    if (mounted) {
      Navigator.pushReplacementNamed(context, AppRoutes.linkEntrada);
    }
  }

  Future<void> _disableCondominio(CondominioAdmin item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Desativar condomínio?'),
        content: Text(
          '${item.nome} deixará de aceitar novas operações administrativas. O histórico será preservado.',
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
            child: const Text('Desativar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.desativarCondominio(item.id);
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorMessage(error))));
      }
    }
  }

  void _setFilter(String? id) {
    setState(() => _filter = id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = AppBreakpoints.isMobile(context);
    final visible = _filter == null
        ? _condominios
        : _condominios.where((item) => item.id == _filter).toList();
    return _loading
        ? const AppLoadingState(label: 'Carregando unidades e Terminais…')
        : _error != null
        ? AppErrorState(message: _error!, onRetry: _load)
        : AppRefreshIndicator(
            onRefresh: _load,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: AppContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppPageHeader(
                      title: 'Condomínios e Terminais',
                      subtitle:
                          'Unidades da empresa e os Terminais instalados em cada uma.',
                      actions: [
                        OutlinedButton.icon(
                          onPressed: _condominios.isEmpty
                              ? null
                              : () => _editTerminal(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Novo Terminal'),
                        ),
                        FilledButton.icon(
                          onPressed: () => _editCondominio(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Novo condomínio'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    if (_condominios.isEmpty)
                      AppEmptyState(
                        icon: Icons.apartment_outlined,
                        title: 'Nenhum condomínio cadastrado',
                        message:
                            'Cadastre a primeira unidade para vincular Terminais e estoque.',
                        action: FilledButton(
                          onPressed: () => _editCondominio(),
                          child: const Text('Cadastrar condomínio'),
                        ),
                      )
                    else ...[
                      Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          SizedBox(
                            width: mobile ? double.infinity : 320,
                            child: DropdownButtonFormField<String?>(
                              initialValue: _filter,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Condomínio',
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: null,
                                  child: Text(
                                    'Todos (${_condominios.length} unidades)',
                                  ),
                                ),
                                for (final item in _condominios)
                                  DropdownMenuItem(
                                    value: item.id,
                                    child: Text(item.nome),
                                  ),
                              ],
                              onChanged: _setFilter,
                            ),
                          ),
                          if (_filter != null)
                            TextButton(
                              onPressed: () => _setFilter(null),
                              child: const Text('Limpar filtro'),
                            ),
                        ],
                      ),
                      for (final condominio in visible) ...[
                        const SizedBox(height: AppSpacing.xxl),
                        _condominioSection(condominio, mobile),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          );
  }

  Widget _condominioSection(CondominioAdmin item, bool mobile) {
    final theme = Theme.of(context);
    final terminais = _terminais
        .where((terminal) => terminal.condominioId == item.id)
        .toList();
    final endereco = item.endereco;
    final meta = [
      item.cnpj?.isNotEmpty == true ? 'CNPJ ${item.cnpj}' : 'Sem CNPJ',
      if (endereco?.cidade?.isNotEmpty == true)
        [
          if (endereco!.rua?.isNotEmpty == true)
            '${endereco.rua}${endereco.numero?.isNotEmpty == true ? ', ${endereco.numero}' : ''}',
          '${endereco.cidade}${endereco.estado?.isNotEmpty == true ? '/${endereco.estado}' : ''}',
        ].join(' – '),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppIconWell(
              item.ativo ? Icons.apartment_outlined : Icons.domain_disabled,
              color: item.ativo ? null : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(item.nome, style: theme.textTheme.titleLarge),
                      if (!item.ativo) const AppStatusBadge(label: 'Inativo'),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (!mobile)
              TextButton(
                onPressed: () => Navigator.pushNamed(context, '/monitoramento'),
                child: const Text('Ver monitoramento'),
              ),
            if (item.ativo && canManageAppCliente())
              IconButton(
                key: Key('qr-entrada-${item.id}'),
                tooltip: 'QR de entrada',
                onPressed: () => _abrirLinkEntrada(item),
                icon: const Icon(Icons.qr_code_2),
              ),
            IconButton(
              tooltip: 'Editar condomínio',
              onPressed: () => _editCondominio(item),
              icon: const Icon(Icons.edit_outlined),
            ),
            PopupMenuButton<String>(
              tooltip: 'Mais ações',
              onSelected: (action) async {
                if (action == 'terminal') await _editTerminal();
                if (action == 'disable') await _disableCondominio(item);
              },
              itemBuilder: (_) => [
                if (item.ativo)
                  const PopupMenuItem(
                    value: 'terminal',
                    child: Text('Novo Terminal'),
                  ),
                if (item.ativo)
                  const PopupMenuItem(
                    value: 'disable',
                    child: Text('Desativar'),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (terminais.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            decoration: BoxDecoration(
              border: Border.symmetric(
                horizontal: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Text(
              'Este condomínio ainda não possui Terminal.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else if (mobile)
          for (final terminal in terminais)
            AppListRow(
              title: terminal.nome,
              meta: [
                if (terminal.serialNumber?.isNotEmpty == true)
                  'Série ${terminal.serialNumber}',
                _pointText(terminal),
              ].join(' · '),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _terminalStatus(terminal),
                  PopupMenuButton<String>(
                    tooltip: 'Ações do Terminal',
                    onSelected: (action) => switch (action) {
                      'pair' => _pairTerminal(terminal),
                      'link' => _linkPoint(terminal),
                      'unlink' => _unlinkPoint(terminal),
                      _ => _editTerminal(terminal),
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'pair',
                        child: Text('Parear Terminal'),
                      ),
                      if (terminal.mercadoPagoTerminalId != null)
                        const PopupMenuItem(
                          value: 'unlink',
                          child: Text('Desvincular Point'),
                        )
                      else if (_podeVincularPoint)
                        const PopupMenuItem(
                          value: 'link',
                          child: Text('Vincular Point'),
                        ),
                      const PopupMenuItem(
                        value: 'edit',
                        child: Text('Editar Terminal'),
                      ),
                    ],
                  ),
                ],
              ),
              onTap: () =>
                  Navigator.pushNamed(context, '/terminais/${terminal.id}'),
            )
        else
          AppTable(
            columns: const [
              DataColumn(label: Text('Nome')),
              DataColumn(label: Text('Número de série')),
              DataColumn(label: Text('IP local')),
              DataColumn(label: Text('Point')),
              DataColumn(label: Text('Status')),
              DataColumn(label: SizedBox.shrink()),
            ],
            rows: [
              for (final terminal in terminais)
                DataRow(
                  onSelectChanged: (_) =>
                      Navigator.pushNamed(context, '/terminais/${terminal.id}'),
                  cells: [
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            terminal.nome,
                            style: theme.textTheme.titleSmall,
                          ),
                          if (terminal.versaoSoftware != null)
                            Text(
                              'Versão ${terminal.versaoSoftware}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    DataCell(_orDash(terminal.serialNumber)),
                    DataCell(_orDash(terminal.ipAddress)),
                    DataCell(_pointCell(terminal)),
                    DataCell(_terminalStatus(terminal)),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Parear Terminal',
                            onPressed: () => _pairTerminal(terminal),
                            icon: const Icon(Icons.qr_code_scanner),
                          ),
                          IconButton(
                            tooltip: 'Editar Terminal',
                            onPressed: () => _editTerminal(terminal),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
      ],
    );
  }

  Widget _pointCell(TerminalAdmin terminal) {
    final theme = Theme.of(context);
    final pointId = terminal.mercadoPagoTerminalId;
    if (pointId != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_resumoMp.rotulo(pointId)),
          IconButton(
            tooltip: 'Desvincular Point',
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            color: theme.colorScheme.onSurfaceVariant,
            onPressed: () => _unlinkPoint(terminal),
            icon: const Icon(Icons.link_off),
          ),
        ],
      );
    }
    if (_podeVincularPoint) {
      return TextButton.icon(
        onPressed: () => _linkPoint(terminal),
        icon: const Icon(Icons.link, size: 18),
        label: const Text('Vincular Point'),
      );
    }
    return Text(
      'Sem Point',
      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
    );
  }

  Widget _orDash(String? value) => Text(
    value?.isNotEmpty == true ? value! : '—',
    style: value?.isNotEmpty == true
        ? null
        : TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
  );

  Widget _terminalStatus(TerminalAdmin terminal) => switch (terminal.status) {
    'ONLINE' => const AppStatusBadge(
      label: 'Online',
      tone: AppStatusTone.success,
    ),
    'OFFLINE' => const AppStatusBadge(label: 'Offline'),
    'MANUTENCAO' => const AppStatusBadge(
      label: 'Manutenção',
      tone: AppStatusTone.warning,
    ),
    final other => AppStatusBadge(
      label: other.isEmpty
          ? 'Sem status'
          : '${other[0]}${other.substring(1).toLowerCase()}',
    ),
  };
}
