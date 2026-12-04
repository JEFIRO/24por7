import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/app_form_dialog.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/app_refresh.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/status_badge.dart';
import '../model/api_client.dart';
import '../model/categoria_produto.dart';

/// Categorias de produto da Empresa e a margem de cada uma. Na entrada por
/// NF-e, o preço de venda sai do custo de uma unidade + a margem.
class CategoriaProdutoPage extends StatefulWidget {
  const CategoriaProdutoPage({super.key, this.repository});
  final CategoriaProdutoRepository? repository;

  @override
  State<CategoriaProdutoPage> createState() => _CategoriaProdutoPageState();
}

class _CategoriaProdutoPageState extends State<CategoriaProdutoPage> {
  late final CategoriaProdutoRepository _repository =
      widget.repository ?? CategoriaProdutoRepository();

  CategoriasProduto? _dados;
  String? _error;
  bool _loading = true;
  bool _salvandoRegra = false;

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
      final dados = await _repository.listar(atualizar: true);
      if (mounted) setState(() => _dados = dados);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static String _message(Object error) =>
      error is ApiException ? error.friendlyMessage : errorMessage(error);

  Future<void> _regra(bool valor) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _salvandoRegra = true);
    try {
      final dados = await _repository.definirNaoReduzirPreco(valor);
      if (mounted) setState(() => _dados = dados);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(_message(error))));
    } finally {
      if (mounted) setState(() => _salvandoRegra = false);
    }
  }

  Future<void> _editar([CategoriaProduto? categoria]) async {
    final mudou = await showAppForm<bool>(
      context: context,
      builder: (_) =>
          _CategoriaDialog(repository: _repository, categoria: categoria),
    );
    if (mudou == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = AppBreakpoints.isMobile(context);
    final dados = _dados;
    return Scaffold(
      floatingActionButton: mobile
          ? FloatingActionButton.extended(
              onPressed: () => _editar(),
              icon: const Icon(Icons.add),
              label: const Text('Nova categoria'),
            )
          : null,
      body: AppRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            AppContent(
              maxWidth: AppLayout.formMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppPageHeader(
                    title: 'Categorias',
                    subtitle:
                        'Organize o catálogo e defina a margem de cada '
                        'categoria. Na entrada por NF-e, o preço de venda sai '
                        'do custo da unidade + a margem.',
                    actions: [
                      if (!mobile)
                        FilledButton.icon(
                          key: const Key('categoria-nova'),
                          onPressed: () => _editar(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Nova categoria'),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (dados == null && _loading)
                    const AppLoadingState(inline: true)
                  else if (dados == null)
                    AppErrorState(message: _error ?? '', onRetry: _load)
                  else ...[
                    _RegraPreco(
                      valor: dados.naoReduzirPreco,
                      salvando: _salvandoRegra,
                      onChanged: _regra,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    for (final categoria in dados.categorias)
                      _CategoriaTile(
                        categoria: categoria,
                        onTap: () => _editar(categoria),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegraPreco extends StatelessWidget {
  const _RegraPreco({
    required this.valor,
    required this.salvando,
    required this.onChanged,
  });
  final bool valor;
  final bool salvando;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: SwitchListTile(
        key: const Key('categoria-nao-reduzir'),
        value: valor,
        onChanged: salvando ? null : onChanged,
        title: const Text('Não baixar o preço quando o custo cair'),
        subtitle: const Text(
          'Vale para todas as categorias. Se a nota nova vier mais barata, o '
          'produto continua com o preço atual; se vier mais cara, o preço sobe.',
        ),
      ),
    );
  }
}

class _CategoriaTile extends StatelessWidget {
  const _CategoriaTile({required this.categoria, required this.onTap});
  final CategoriaProduto categoria;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final margem = categoria.margemTexto;
    final produtos = categoria.totalProdutos;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      title: Text(
        categoria.nome,
        style: categoria.ativo
            ? null
            : TextStyle(color: theme.colorScheme.onSurfaceVariant),
      ),
      subtitle: Text(
        '$produtos ${produtos == 1 ? 'produto' : 'produtos'}'
        '${categoria.ativo ? '' : ' · desativada'}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppStatusBadge(
            label: margem == null ? 'Sem margem' : '+ $margem',
            tone: margem == null ? AppStatusTone.neutral : AppStatusTone.info,
          ),
          const SizedBox(width: AppSpacing.sm),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _CategoriaDialog extends StatefulWidget {
  const _CategoriaDialog({required this.repository, this.categoria});
  final CategoriaProdutoRepository repository;
  final CategoriaProduto? categoria;

  @override
  State<_CategoriaDialog> createState() => _CategoriaDialogState();
}

class _CategoriaDialogState extends State<_CategoriaDialog> {
  final _form = GlobalKey<FormState>();
  late final _nome = TextEditingController(text: widget.categoria?.nome);
  late final _margem = TextEditingController(
    text: widget.categoria?.margemTexto?.replaceAll('%', ''),
  );
  late bool _ativo = widget.categoria?.ativo ?? true;
  bool _salvando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _margem.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nome.dispose();
    _margem.dispose();
    super.dispose();
  }

  double? get _margemValor {
    final t = _margem.text.trim().replaceAll(',', '.');
    return t.isEmpty ? null : double.tryParse(t);
  }

  /// Exemplo com custo de R$ 4,00, como o servidor calcula (para cima nos
  /// 10 centavos).
  String? get _exemplo {
    final m = _margemValor;
    if (m == null) return null;
    final centavos = (400 * (1 + m / 100)).ceil();
    final dezenas = (centavos / 10).ceil() * 10;
    final reais = (dezenas / 100).toStringAsFixed(2).replaceAll('.', ',');
    return 'Ex.: custo da unidade R\$ 4,00 → venda R\$ $reais';
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _salvando = true;
      _erro = null;
    });
    final atual = widget.categoria;
    try {
      if (atual == null) {
        await widget.repository.criar(
          nome: _nome.text.trim(),
          margemPercentual: _margemValor,
        );
      } else {
        await widget.repository.atualizar(
          atual.id,
          nome: _nome.text.trim(),
          margemPercentual: _margemValor,
          semMargem: _margemValor == null,
          ativo: _ativo,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _erro = error is ApiException
              ? error.friendlyMessage
              : errorMessage(error),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _remover() async {
    setState(() => _salvando = true);
    try {
      await widget.repository.remover(widget.categoria!.id);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _erro = error is ApiException
              ? error.friendlyMessage
              : errorMessage(error);
          _salvando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoria = widget.categoria;
    return AppFormDialog(
      title: Text(categoria == null ? 'Nova categoria' : 'Editar categoria'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('categoria-nome'),
                controller: _nome,
                autofocus: categoria == null,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nome',
                  hintText: 'Ex.: Gelados',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Informe o nome' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('categoria-margem'),
                controller: _margem,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(r'^\d{0,4}([,.]\d{0,2})?'),
                  ),
                ],
                decoration: InputDecoration(
                  labelText: 'Margem sobre o custo (opcional)',
                  suffixText: '%',
                  helperText:
                      _exemplo ??
                      'Sem margem, o preço é digitado na revisão da nota.',
                ),
                validator: (_) {
                  final m = _margemValor;
                  if (_margem.text.trim().isNotEmpty && m == null) {
                    return 'Margem inválida';
                  }
                  if (m != null && m > 1000) return 'Use até 1000%';
                  return null;
                },
              ),
              if (categoria != null) ...[
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _ativo,
                  onChanged: (v) => setState(() => _ativo = v),
                  title: const Text('Ativa'),
                  subtitle: const Text(
                    'Desativada, não aparece para novos produtos.',
                  ),
                ),
              ],
              if (_erro != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _erro!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (categoria != null && categoria.totalProdutos == 0)
          TextButton(
            onPressed: _salvando ? null : _remover,
            child: const Text('Excluir'),
          ),
        TextButton(
          onPressed: _salvando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('categoria-salvar'),
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando…' : 'Salvar'),
        ),
      ],
    );
  }
}
