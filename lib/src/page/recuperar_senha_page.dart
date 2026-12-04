import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/formatters/app_validators.dart';
import '../../core/formatters/mask_input_formatter.dart';
import '../../core/theme/app_brand.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_feedback.dart';
import '../model/api_client.dart';
import '../model/recuperacao_senha_repository.dart';

enum _Etapa { cpf, codigo, senha }

/// Recuperação de senha do gestor: CPF, código enviado por e-mail e nova
/// senha. Ao concluir, volta ao login devolvendo o CPF para preencher o campo.
class RecuperarSenhaPage extends StatefulWidget {
  const RecuperarSenhaPage({super.key, this.cpfInicial = '', this.repository});
  final String cpfInicial;
  final RecuperacaoSenhaRepository? repository;

  @override
  State<RecuperarSenhaPage> createState() => _RecuperarSenhaPageState();
}

class _RecuperarSenhaPageState extends State<RecuperarSenhaPage> {
  late final RecuperacaoSenhaRepository _repository =
      widget.repository ?? RecuperacaoSenhaRepository();
  final _formKey = GlobalKey<FormState>();
  late final _cpf = TextEditingController(text: widget.cpfInicial);
  final _codigo = TextEditingController();
  final _senha = TextEditingController();
  final _confirmacao = TextEditingController();
  _Etapa _etapa = _Etapa.cpf;
  String? _token;
  bool _loading = false;
  bool _mostrarSenha = false;
  String? _error;

  String get _cpfDigitos => _cpf.text.replaceAll(RegExp(r'\D'), '');

  @override
  void dispose() {
    _cpf.dispose();
    _codigo.dispose();
    _senha.dispose();
    _confirmacao.dispose();
    super.dispose();
  }

  Future<void> _executar(Future<void> Function() acao) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await acao();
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

  Future<void> _enviarCodigo() => _executar(() async {
    await _repository.solicitar(_cpfDigitos);
    if (!mounted) return;
    _codigo.clear();
    setState(() => _etapa = _Etapa.codigo);
  });

  Future<void> _reenviar() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _repository.solicitar(_cpfDigitos);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enviamos um novo código.')),
        );
      }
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

  Future<void> _validarCodigo() => _executar(() async {
    final token = await _repository.validarCodigo(
      _cpfDigitos,
      _codigo.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _token = token;
      _etapa = _Etapa.senha;
    });
  });

  Future<void> _redefinir() => _executar(() async {
    await _repository.redefinir(
      cpf: _cpfDigitos,
      token: _token!,
      novaSenha: _senha.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Senha redefinida. Entre com a nova senha.'),
      ),
    );
    Navigator.of(context).pop(_cpf.text);
  });

  void _voltarAoCpf() => setState(() {
    _etapa = _Etapa.cpf;
    _error = null;
    _token = null;
  });

  Widget _olho() => IconButton(
    tooltip: _mostrarSenha ? 'Esconder senha' : 'Mostrar senha',
    onPressed: () => setState(() => _mostrarSenha = !_mostrarSenha),
    icon: Icon(
      _mostrarSenha ? Icons.visibility_off_outlined : Icons.visibility_outlined,
    ),
  );

  List<Widget> _campos() => switch (_etapa) {
    _Etapa.cpf => [
      TextFormField(
        key: const Key('recuperar-cpf'),
        controller: _cpf,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'CPF',
          prefixIcon: Icon(Icons.badge_outlined),
        ),
        keyboardType: TextInputType.number,
        inputFormatters: [MaskInputFormatter.cpf],
        validator: AppValidators.cpf(),
        onFieldSubmitted: (_) => _enviarCodigo(),
      ),
    ],
    _Etapa.codigo => [
      TextFormField(
        key: const Key('recuperar-codigo'),
        controller: _codigo,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Código de 6 dígitos',
          prefixIcon: Icon(Icons.pin_outlined),
        ),
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '')
            ? null
            : 'O código tem 6 dígitos',
        onFieldSubmitted: (_) => _validarCodigo(),
      ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.sm,
        children: [
          TextButton(
            onPressed: _loading ? null : _reenviar,
            child: const Text('Reenviar código'),
          ),
          TextButton(
            onPressed: _loading ? null : _voltarAoCpf,
            child: const Text('Trocar CPF'),
          ),
        ],
      ),
    ],
    _Etapa.senha => [
      TextFormField(
        key: const Key('recuperar-senha'),
        controller: _senha,
        autofocus: true,
        obscureText: !_mostrarSenha,
        autofillHints: const [AutofillHints.newPassword],
        decoration: InputDecoration(
          labelText: 'Nova senha',
          helperText: 'Pelo menos 8 caracteres.',
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: _olho(),
        ),
        validator: (v) => (v?.length ?? 0) < 8
            ? 'Use pelo menos 8 caracteres'
            : (v!.length > 100 ? 'Use no máximo 100 caracteres' : null),
      ),
      const SizedBox(height: AppSpacing.lg),
      TextFormField(
        key: const Key('recuperar-confirmacao'),
        controller: _confirmacao,
        obscureText: !_mostrarSenha,
        autofillHints: const [AutofillHints.newPassword],
        decoration: InputDecoration(
          labelText: 'Repita a nova senha',
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: _olho(),
        ),
        validator: (v) => v == _senha.text ? null : 'As senhas não conferem',
        onFieldSubmitted: (_) => _redefinir(),
      ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (titulo, texto, acao, rotulo, icone) = switch (_etapa) {
      _Etapa.cpf => (
        'Recuperar senha',
        'Informe o CPF do gestor. Se ele estiver cadastrado, enviamos um '
            'código para o e-mail da conta.',
        _enviarCodigo,
        'Enviar código',
        Icons.mail_outline,
      ),
      _Etapa.codigo => (
        'Confira seu e-mail',
        'Digite o código de 6 dígitos que enviamos. Ele vale por 15 minutos.',
        _validarCodigo,
        'Validar código',
        Icons.check,
      ),
      _Etapa.senha => (
        'Crie uma nova senha',
        'Ela substitui a senha antiga em todos os aparelhos.',
        _redefinir,
        'Salvar nova senha',
        Icons.lock_reset,
      ),
    };
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      titulo,
                      style: AppBrand.display(theme.textTheme.headlineMedium),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      texto,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    ..._campos(),
                    AppReveal(
                      child: _error == null
                          ? null
                          : Padding(
                              key: ValueKey(_error),
                              padding: const EdgeInsets.only(
                                top: AppSpacing.lg,
                              ),
                              child: Text(
                                _error!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    FilledButton.icon(
                      key: const Key('recuperar-acao'),
                      onPressed: _loading ? null : acao,
                      icon: AppBusyIcon(busy: _loading, icon: icone),
                      label: Text(rotulo),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
