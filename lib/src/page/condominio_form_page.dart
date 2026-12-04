import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/formatters/app_validators.dart';
import '../../core/formatters/mask_input_formatter.dart';
import '../../core/formatters/text_input_formatters.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/status_badge.dart';
import '../model/cep_service.dart';
import '../model/operational_repository.dart';

/// Cadastro e edição de condomínio em tela cheia. Devolve true ao salvar.
/// Os limites dos campos seguem `CondominioRequest` e `EnderecoDTO` do back.
class CondominioFormPage extends StatefulWidget {
  const CondominioFormPage({
    super.key,
    required this.repository,
    this.current,
    this.cepService,
  });

  final OperationalRepository repository;
  final CondominioAdmin? current;

  /// Busca do endereço pelo CEP. Padrão: ViaCEP com BrasilAPI de reserva.
  final CepService? cepService;

  @override
  State<CondominioFormPage> createState() => _CondominioFormPageState();
}

class _CondominioFormPageState extends State<CondominioFormPage> {
  final _form = GlobalKey<FormState>();
  late final _nome = TextEditingController(text: widget.current?.nome);
  late final _cnpj = TextEditingController(
    text: MaskInputFormatter.cnpj.apply(widget.current?.cnpj ?? ''),
  );
  late final _cep = TextEditingController(
    text: MaskInputFormatter.cep.apply(widget.current?.endereco?.cep ?? ''),
  );
  late final _rua = TextEditingController(text: widget.current?.endereco?.rua);
  late final _numero = TextEditingController(
    text: widget.current?.endereco?.numero,
  );
  late final _complemento = TextEditingController(
    text: widget.current?.endereco?.complemento,
  );
  late final _bairro = TextEditingController(
    text: widget.current?.endereco?.bairro,
  );
  late final _cidade = TextEditingController(
    text: widget.current?.endereco?.cidade,
  );
  late final _uf = TextEditingController(
    text: widget.current?.endereco?.estado?.toUpperCase(),
  );

  late final _cepLookup = CepLookupController(
    cep: _cep,
    logradouro: _rua,
    bairro: _bairro,
    cidade: _cidade,
    uf: _uf,
    service: widget.cepService,
  )..addListener(_onCepStatus);

  void _onCepStatus() {
    if (mounted) setState(() {});
  }

  bool _saving = false;
  String? _error;

  bool get _editing => widget.current != null;

  @override
  void dispose() {
    _cepLookup
      ..removeListener(_onCepStatus)
      ..dispose();
    for (final c in [
      _nome,
      _cnpj,
      _cep,
      _rua,
      _numero,
      _complemento,
      _bairro,
      _cidade,
      _uf,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _digits(TextEditingController c) =>
      c.text.replaceAll(RegExp(r'\D'), '');

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.repository.salvarCondominio(
        id: widget.current?.id,
        nome: _nome.text.trim(),
        cnpj: _digits(_cnpj).isEmpty ? null : _digits(_cnpj),
        endereco: AddressAdmin(
          rua: _rua.text.trim(),
          numero: _numero.text.trim(),
          complemento: _complemento.text.trim(),
          bairro: _bairro.text.trim(),
          cidade: _cidade.text.trim(),
          estado: _uf.text.trim().toUpperCase(),
          cep: _digits(_cep),
        ),
      );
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
        title: Text(_editing ? 'Editar condomínio' : 'Novo condomínio'),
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
                        subtitle: 'Como o condomínio aparece no painel.',
                      ),
                      TextFormField(
                        controller: _nome,
                        autofocus: !_editing,
                        maxLength: 150,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Nome do condomínio',
                        ),
                        validator: AppValidators.todos([
                          AppValidators.obrigatorio('Informe o nome'),
                          AppValidators.maximo(150),
                        ]),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _cnpj,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        inputFormatters: const [MaskInputFormatter.cnpj],
                        decoration: const InputDecoration(
                          labelText: 'CNPJ (opcional)',
                          hintText: '00.000.000/0000-00',
                        ),
                        validator: AppValidators.cnpj(opcional: true),
                      ),
                      const SizedBox(height: AppSpacing.section),
                      const AppSectionTitle(
                        'Endereço',
                        subtitle: 'Onde o mercado está instalado.',
                      ),
                      _row(
                        mobile,
                        TextFormField(
                          controller: _cep,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: const [MaskInputFormatter.cep],
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          decoration: InputDecoration(
                            labelText: 'CEP',
                            hintText: '00000-000',
                            helperText: _cepLookup.helper,
                            helperMaxLines: 2,
                            suffixIcon: _cepLookup.buscando
                                ? const Padding(
                                    padding: EdgeInsets.all(AppSpacing.md),
                                    child: SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          validator: _cepLookup.validator,
                        ),
                        TextFormField(
                          controller: _numero,
                          maxLength: 20,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Número',
                            counterText: '',
                          ),
                          validator: AppValidators.todos([
                            AppValidators.obrigatorio(
                              'Informe o número (ou S/N)',
                            ),
                            AppValidators.maximo(20),
                          ]),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _text(
                        _rua,
                        'Rua ou avenida',
                        max: 180,
                        obrigatorio: 'Informe a rua',
                      ),
                      _text(_complemento, 'Complemento (opcional)', max: 100),
                      _text(
                        _bairro,
                        'Bairro',
                        max: 100,
                        obrigatorio: 'Informe o bairro',
                      ),
                      _row(
                        mobile,
                        _text(
                          _cidade,
                          'Cidade',
                          max: 100,
                          obrigatorio: 'Informe a cidade',
                          padding: false,
                          readOnly: _cepLookup.enderecoConfirmado,
                        ),
                        TextFormField(
                          controller: _uf,
                          readOnly: _cepLookup.enderecoConfirmado,
                          textCapitalization: TextCapitalization.characters,
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp('[A-Za-z]'),
                            ),
                            LengthLimitingTextInputFormatter(2),
                            const UpperCaseInputFormatter(),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'UF',
                            hintText: 'SP',
                          ),
                          validator: AppValidators.uf,
                          onFieldSubmitted: (_) => _save(),
                        ),
                        flexA: 3,
                        flexB: 1,
                      ),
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

  /// Dois campos lado a lado; no celular, um embaixo do outro só quando o
  /// segundo é largo (o par cidade/UF continua em linha).
  Widget _row(
    bool mobile,
    Widget a,
    Widget b, {
    int flexA = 1,
    int flexB = 1,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: flexA, child: a),
      SizedBox(width: mobile ? AppSpacing.md : AppSpacing.xl),
      Expanded(flex: flexB, child: b),
    ],
  );

  Widget _text(
    TextEditingController controller,
    String label, {
    required int max,
    String? obrigatorio,
    bool padding = true,
    bool readOnly = false,
  }) {
    final field = TextFormField(
      controller: controller,
      readOnly: readOnly,
      maxLength: max,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label, counterText: ''),
      validator: AppValidators.todos([
        if (obrigatorio != null) AppValidators.obrigatorio(obrigatorio),
        AppValidators.maximo(max),
      ]),
    );
    return padding
        ? Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: field,
          )
        : field;
  }
}
