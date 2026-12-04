import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/app_refresh.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/status_badge.dart';
import '../model/promocao.dart';
import '../model/sugestao_produto.dart';
import '../model/sugestao_produto_repository.dart';

/// Sugestões que os moradores enviam pelo App Cliente. A marcação é só para
/// organizar o trabalho do operador: o morador não recebe retorno.
class SugestaoProdutoPage extends StatefulWidget {
  const SugestaoProdutoPage({super.key, this.repository});
  final SugestaoProdutoRepository? repository;

  @override
  State<SugestaoProdutoPage> createState() => _SugestaoProdutoPageState();
}

class _SugestaoProdutoPageState extends State<SugestaoProdutoPage> {
  late final SugestaoProdutoRepository _repository =
      widget.repository ?? SugestaoProdutoRepository();
  List<SugestaoProdutoGrupo> _items = const [];
  List<CondominioResumo> _condominios = const [];
  StatusSugestao? _status = StatusSugestao.pendente;
  String? _condominioId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _repository.listar(condominioId: _condominioId, status: _status),
        if (_condominios.isEmpty)
          _repository.condominios()
        else
          Future.value(_condominios),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0] as List<SugestaoProdutoGrupo>;
          _condominios = results[1] as List<CondominioResumo>;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _mark(SugestaoProdutoGrupo grupo, StatusSugestao status) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repository.alterarStatus(grupo, status);
      messenger.showSnackBar(
        SnackBar(
          content: Text('“${grupo.nome}” marcada como ${_label(status)}.'),
        ),
      );
      await _load();
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Não foi possível marcar: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = AppBreakpoints.isMobile(context);
    return Scaffold(
      body: AppRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            AppContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppPageHeader(
                    title: 'Sugestões de produto',
                    subtitle:
                        'Produtos que os moradores pediram pelo app. A marcação é só para sua organização: o morador não é avisado.',
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final status in StatusSugestao.values)
                        ChoiceChip(
                          label: Text(_filterLabel(status)),
                          selected: _status == status,
                          onSelected: (_) {
                            setState(() => _status = status);
                            _load();
                          },
                        ),
                      ChoiceChip(
                        label: const Text('Todas'),
                        selected: _status == null,
                        onSelected: (_) {
                          setState(() => _status = null);
                          _load();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: mobile ? double.infinity : 260,
                    child: DropdownButtonFormField<String?>(
                      initialValue: _condominioId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Condomínio',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Todos os condomínios'),
                        ),
                        ..._condominios.map(
                          (e) => DropdownMenuItem(
                            value: e.id,
                            child: Text(e.nome),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        _condominioId = v;
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (_loading)
                    const AppLoadingState(
                      label: 'Carregando sugestões…',
                      inline: true,
                    )
                  else if (_error != null)
                    AppErrorState(
                      title: 'Não foi possível carregar as sugestões',
                      message: _error!,
                      onRetry: _load,
                    )
                  else if (_items.isEmpty)
                    const AppEmptyState(
                      icon: Icons.lightbulb_outline,
                      title: 'Nenhuma sugestão aqui',
                      message:
                          'Quando os moradores sugerirem produtos pelo app, eles aparecem nesta lista, agrupados por condomínio.',
                    )
                  else
                    for (final (i, grupo) in _items.indexed)
                      AppListRow(
                        entranceIndex: i,
                        title: grupo.nome,
                        meta:
                            '${_moradores(grupo.moradores)} · ${grupo.condominioNome}\n'
                            'Última sugestão em ${_date(grupo.ultimaSugestaoEm)}',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _badge(grupo.status),
                            PopupMenuButton<StatusSugestao>(
                              tooltip: 'Marcar sugestão',
                              onSelected: (status) => _mark(grupo, status),
                              itemBuilder: (_) => [
                                for (final status in StatusSugestao.values)
                                  if (status != grupo.status)
                                    PopupMenuItem(
                                      value: status,
                                      child: Text(_action(status)),
                                    ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  const SizedBox(height: 88),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _label(StatusSugestao status) => switch (status) {
  StatusSugestao.pendente => 'pendente',
  StatusSugestao.vouColocar => 'vou colocar',
  StatusSugestao.descartada => 'descartada',
};

String _filterLabel(StatusSugestao status) => switch (status) {
  StatusSugestao.pendente => 'Pendentes',
  StatusSugestao.vouColocar => 'Vou colocar',
  StatusSugestao.descartada => 'Descartadas',
};

String _action(StatusSugestao status) => switch (status) {
  StatusSugestao.pendente => 'Voltar para pendente',
  StatusSugestao.vouColocar => 'Vou colocar',
  StatusSugestao.descartada => 'Descartar',
};

AppStatusBadge _badge(StatusSugestao status) => AppStatusBadge(
  label: switch (status) {
    StatusSugestao.pendente => 'Pendente',
    StatusSugestao.vouColocar => 'Vou colocar',
    StatusSugestao.descartada => 'Descartada',
  },
  tone: switch (status) {
    StatusSugestao.pendente => AppStatusTone.info,
    StatusSugestao.vouColocar => AppStatusTone.success,
    StatusSugestao.descartada => AppStatusTone.neutral,
  },
);

String _moradores(int count) => count == 1 ? '1 morador' : '$count moradores';

String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
