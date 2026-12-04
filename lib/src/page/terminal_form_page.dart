import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';

import '../../core/formatters/app_validators.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/status_badge.dart';
import '../model/operational_repository.dart';
import 'terminal_pairing.dart';

/// Cadastro e edição de Terminal em tela cheia. Devolve true ao salvar.
/// Os limites dos campos seguem `TerminalRequest` do back. Série, MAC e IP
/// não aparecem: o pareamento (QR Code ou código) grava esses dados sozinho.
class TerminalFormPage extends StatefulWidget {
  const TerminalFormPage({
    super.key,
    required this.repository,
    required this.condominios,
    this.initialCondominioId,
    this.current,
  });

  final OperationalRepository repository;
  final List<CondominioAdmin> condominios;
  final String? initialCondominioId;
  final TerminalAdmin? current;

  @override
  State<TerminalFormPage> createState() => _TerminalFormPageState();
}

class _TerminalFormPageState extends State<TerminalFormPage> {
  final _form = GlobalKey<FormState>();
  late final _nome = TextEditingController(text: widget.current?.nome);
  final _codigo = TextEditingController();
  String? _condominioId;

  // Se o pareamento falhar depois do cadastro, um novo "Salvar" não duplica
  // o Terminal.
  String? _createdId;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.current != null;

  @override
  void initState() {
    super.initState();
    final inicial = widget.current?.condominioId ?? widget.initialCondominioId;
    _condominioId = widget.condominios.any((c) => c.id == inicial)
        ? inicial
        : (widget.condominios.length == 1 ? widget.condominios.first.id : null);
  }

  @override
  void dispose() {
    _nome.dispose();
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final saved = await widget.repository.salvarTerminal(
        id: widget.current?.id ?? _createdId,
        condominioId: _condominioId!,
        nome: _nome.text.trim(),
        // Na edição, mantém o que o pareamento gravou.
        serialNumber: widget.current?.serialNumber,
        macAddress: widget.current?.macAddress,
        ipAddress: widget.current?.ipAddress,
      );
      _createdId = saved.id;
      final code = parsePairingCode(_codigo.text);
      if (code != null) {
        try {
          await widget.repository.parearTerminal(saved.id, code);
        } catch (error) {
          if (mounted) {
            setState(
              () => _error =
                  'Terminal salvo, mas não pareado: ${pairingErrorMessage(error)}',
            );
          }
          return;
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget get _saveButton => FilledButton(
    onPressed: _saving ? null : _save,
    child: Text(_saving ? 'Salvando…' : 'Salvar'),
  );

  @override
  Widget build(BuildContext context) {
    final mobile = AppBreakpoints.isMobile(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Editar Terminal' : 'Novo Terminal'),
        actions: mobile
            ? null
            : [
                TextButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
                const SizedBox(width: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.lg),
                  child: _saveButton,
                ),
              ],
      ),
      bottomNavigationBar: mobile
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: _saveButton,
              ),
            )
          : null,
      body: Form(
        key: _form,
        child: ListView(
          children: [
            AppContent(
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppLayout.formMaxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[
                        AppBanner(
                          tone: AppStatusTone.critical,
                          message: _error!,
                        ),
                        const SizedBox(height: AppSpacing.xl),
                      ],
                      const AppSectionTitle(
                        'Identificação',
                        subtitle: 'Onde o Terminal fica e como ele se chama.',
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: _condominioId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Condomínio',
                          prefixIcon: const Icon(Icons.apartment_outlined),
                          helperText: _editing
                              ? 'O condomínio não muda depois do cadastro.'
                              : null,
                        ),
                        items: widget.condominios
                            .map(
                              (item) => DropdownMenuItem(
                                value: item.id,
                                child: Text(
                                  item.nome,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: _editing
                            ? null
                            : (value) => setState(() => _condominioId = value),
                        validator: AppValidators.selecionado(
                          'Escolha o condomínio',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _nome,
                        autofocus: !_editing,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Nome do Terminal',
                          hintText: 'Ex.: Terminal da portaria',
                        ),
                        validator: AppValidators.todos([
                          AppValidators.obrigatorio('Informe o nome'),
                          AppValidators.maximo(80),
                        ]),
                      ),
                      const SizedBox(height: AppSpacing.section),
                      const AppSectionTitle(
                        'Pareamento',
                        subtitle:
                            'Digite ou leia o código que aparece na tela do '
                            'Terminal. Dá para parear depois, pela lista.',
                      ),
                      PairingCodeField(controller: _codigo, enabled: !_saving),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
