import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/formatters/app_formatters.dart';
import '../../core/formatters/app_validators.dart';
import '../../core/formatters/mask_input_formatter.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/navigation/welcome_state.dart';
import '../../core/theme/app_brand.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/app_entrance.dart';
import '../../core/widgets/app_feedback.dart';
import '../../core/widgets/app_form_dialog.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/status_badge.dart';
import '../model/api_client.dart';
import '../model/empresa_branding.dart';
import '../model/equipe.dart';
import '../model/equipe_repository.dart';

enum _Estado { carregando, invalido, semConexao, formulario }

/// Aviso de banner do aceite; [irParaLogin] acrescenta o atalho ao login.
typedef _Aviso = ({String mensagem, bool irParaLogin});

/// Tela pública de aceite do convite para a equipe (`/convite-equipe`).
///
/// Chega pelo link do e-mail, com o [token] na URL, ou pelo "Recebi um
/// convite" do login, já com o [convite] consultado. Ao aceitar, a sessão
/// passa a ser a da pessoa convidada e o painel abre no início.
class ConviteEquipePage extends StatefulWidget {
  const ConviteEquipePage({
    required this.token,
    this.convite,
    this.repository,
    this.limparUrl = false,
    super.key,
  });

  /// Token do link ou código do e-mail. Vazio leva direto a "inválido".
  final String token;
  final ConvitePublico? convite;
  final EquipeRepository? repository;

  /// Tira o `?token=` da barra de endereço (web) depois de lido.
  final bool limparUrl;

  @override
  State<ConviteEquipePage> createState() => _ConviteEquipePageState();
}

class _ConviteEquipePageState extends State<ConviteEquipePage> {
  late final EquipeRepository _repository =
      widget.repository ?? EquipeRepository();
  final _formKey = GlobalKey<FormState>();
  final _cpf = TextEditingController();
  final _senha = TextEditingController();
  final _sobrenome = TextEditingController();

  late _Estado _estado = widget.convite != null
      ? _Estado.formulario
      : widget.token.trim().isEmpty
      ? _Estado.invalido
      : _Estado.carregando;
  late ConvitePublico? _convite = widget.convite;
  bool _enviando = false;
  bool _mostrarSenha = false;
  bool _tentouEnviar = false;
  _Aviso? _aviso;

  /// Erros que o servidor apontou em cada campo; somem ao editar o campo.
  final _errosServidor = <String, String>{};

  @override
  void initState() {
    super.initState();
    if (widget.limparUrl && kIsWeb) {
      // O token fica só em memória: fora do histórico e de links copiados.
      SystemNavigator.routeInformationUpdated(
        uri: Uri(path: AppRoutes.conviteEquipe),
        replace: true,
      );
    }
    if (_estado == _Estado.carregando) _carregar();
  }

  @override
  void dispose() {
    _cpf.dispose();
    _senha.dispose();
    _sobrenome.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() => _estado = _Estado.carregando);
    try {
      final convite = await _repository.consultarConvite(widget.token.trim());
      if (!mounted) return;
      setState(() {
        _convite = convite;
        _estado = _Estado.formulario;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      // Falha de rede não quer dizer convite inválido: oferece tentar de novo.
      setState(
        () => _estado = error.isConnectionProblem
            ? _Estado.semConexao
            : _Estado.invalido,
      );
    } catch (_) {
      if (mounted) setState(() => _estado = _Estado.semConexao);
    }
  }

  void _avisarFalhaDeRede(VoidCallback tentarDeNovo) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Não foi possível concluir. Verifique sua conexão.',
          ),
          action: SnackBarAction(
            label: 'Tentar novamente',
            onPressed: tentarDeNovo,
          ),
        ),
      );
  }

  Future<void> _aceitar() async {
    if (_enviando) return;
    if (!_tentouEnviar) setState(() => _tentouEnviar = true);
    _errosServidor.clear();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _enviando = true;
      _aviso = null;
    });
    try {
      await _repository.aceitarConvite(
        token: widget.token.trim(),
        cpf: _cpf.text.replaceAll(RegExp(r'\D'), ''),
        senha: _senha.text,
        sobrenome: _sobrenome.text,
      );
      TextInput.finishAutofillContext();
      await WelcomeState.markSeen();
      await loadBranding();
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.dashboard, (_) => false);
    } on ApiException catch (error) {
      if (mounted) _tratarErro(error);
    } catch (_) {
      if (mounted) _avisarFalhaDeRede(_aceitar);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  void _tratarErro(ApiException error) {
    if (error.isConnectionProblem) {
      _avisarFalhaDeRede(_aceitar);
      return;
    }
    if (error.code == 'STAFF_INVITATION_INVALID') {
      setState(() => _estado = _Estado.invalido);
      return;
    }
    _Aviso aviso(String mensagem, {bool irParaLogin = false}) =>
        (mensagem: mensagem, irParaLogin: irParaLogin);
    final banner = switch (error.code) {
      'EMAIL_ALREADY_REGISTERED' => aviso(
        'Já existe uma conta com o e-mail do convite. Informe o CPF dessa '
        'conta e a senha dela.',
      ),
      'STAFF_ACCOUNT_OTHER_COMPANY' => aviso(
        'Este CPF já está vinculado a outra empresa. Fale com o administrador.',
      ),
      'STAFF_ALREADY_MEMBER' => aviso(
        'Você já faz parte desta equipe. Entre com seu CPF e senha.',
        irParaLogin: true,
      ),
      'STAFF_ACCOUNT_NOT_ELIGIBLE' => aviso(
        'Esta conta não pode entrar em uma equipe.',
      ),
      'USER_DISABLED' => aviso(
        'Esta conta está desativada. Fale com o administrador.',
      ),
      'LOGIN_RATE_LIMITED' => aviso(
        'Muitas tentativas. Tente novamente em alguns minutos.',
      ),
      _ => null,
    };
    if (banner != null) {
      setState(() => _aviso = banner);
      return;
    }
    if (error.statusCode == 401) {
      _errosServidor['senha'] =
          'Este CPF já tem conta no App 24/7. Digite a senha que você já '
          'usa nele.';
    } else if (error.code == 'INVALID_CPF') {
      _errosServidor['cpf'] = 'Confira o CPF informado.';
    } else if (error.code == 'VALIDATION_ERROR') {
      const campos = {'cpf', 'senha', 'sobrenome'};
      for (final campo in campos) {
        final mensagem = error.fieldError(campo);
        if (mensagem != null) _errosServidor[campo] = mensagem;
      }
      if (_errosServidor.isEmpty) {
        setState(
          () => _aviso = (mensagem: error.friendlyMessage, irParaLogin: false),
        );
        return;
      }
    } else {
      setState(() => _aviso = (mensagem: error.message, irParaLogin: false));
      return;
    }
    _formKey.currentState?.validate();
  }

  FormFieldValidator<String> _comServidor(
    String campo,
    FormFieldValidator<String> local,
  ) =>
      (value) => local(value) ?? _errosServidor[campo];

  void _editou(String campo) {
    if (_errosServidor.remove(campo) != null) {
      _formKey.currentState?.validate();
    }
  }

  void _irParaLogin() => Navigator.of(
    context,
  ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Navigator.of(context).canPop() ? AppBar() : null,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: AnimatedSwitcher(
              duration: AppMotion.of(context, AppMotion.base),
              child: switch (_estado) {
                _Estado.carregando => const _Carregando(),
                _Estado.invalido => _Invalido(onLogin: _irParaLogin),
                _Estado.semConexao => AppErrorState(
                  key: const ValueKey('sem-conexao'),
                  title: 'Não foi possível abrir o convite',
                  message: 'Verifique sua conexão e tente de novo.',
                  onRetry: _carregar,
                ),
                _Estado.formulario => _formulario(context),
              },
            ),
          ),
        ),
      ),
    ),
  );

  Widget _formulario(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final convite = _convite!;
    final destaque = theme.textTheme.bodyLarge?.copyWith(
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    );
    final sessaoAberta = ApiClient.instance.isAuthenticated;
    return Form(
      key: _formKey,
      autovalidateMode: _tentouEnviar
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: AutofillGroup(
        onDisposeAction: AutofillContextAction.cancel,
        child: Column(
          key: const ValueKey('formulario'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: AppEntrance(
                child: BrandLogo(size: 96, animated: true, cycles: 1),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Você foi convidado para a equipe',
              style: AppBrand.display(theme.textTheme.headlineMedium),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text.rich(
              TextSpan(
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                children: [
                  TextSpan(text: convite.empresaNome, style: destaque),
                  const TextSpan(text: ' convidou '),
                  TextSpan(text: convite.nome, style: destaque),
                  const TextSpan(text: ' para acessar o painel como '),
                  TextSpan(text: convite.papel.label, style: destaque),
                  const TextSpan(text: '.'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Convite enviado para ${convite.emailMascarado} · válido até '
              '${AppFormatters.dateTime(convite.expiresAt)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            TextFormField(
              key: const Key('convite-cpf'),
              controller: _cpf,
              enabled: !_enviando,
              decoration: const InputDecoration(
                labelText: 'CPF',
                hintText: '000.000.000-00',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              inputFormatters: const [MaskInputFormatter.cpf],
              validator: _comServidor('cpf', AppValidators.cpf()),
              onChanged: (_) => _editou('cpf'),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextFormField(
              key: const Key('convite-senha'),
              controller: _senha,
              enabled: !_enviando,
              obscureText: !_mostrarSenha,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Senha',
                prefixIcon: const Icon(Icons.lock_outline),
                helperText:
                    'Se você ainda não tem conta no App 24/7, crie sua senha '
                    'agora. Se já usa o App 24/7 com este CPF, digite a senha '
                    'que você já usa.',
                helperMaxLines: 4,
                errorMaxLines: 3,
                suffixIcon: IconButton(
                  tooltip: _mostrarSenha ? 'Esconder senha' : 'Mostrar senha',
                  onPressed: () =>
                      setState(() => _mostrarSenha = !_mostrarSenha),
                  icon: Icon(
                    _mostrarSenha
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
              validator: _comServidor('senha', (v) {
                final tamanho = v?.length ?? 0;
                if (tamanho == 0) return 'Informe a senha';
                if (tamanho < 8) return 'Use pelo menos 8 caracteres';
                if (tamanho > 72) return 'Use no máximo 72 caracteres';
                return null;
              }),
              onChanged: (_) => _editou('senha'),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextFormField(
              key: const Key('convite-sobrenome'),
              controller: _sobrenome,
              enabled: !_enviando,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.familyName],
              decoration: const InputDecoration(
                labelText: 'Sobrenome (opcional)',
                prefixIcon: Icon(Icons.person_outline),
              ),
              inputFormatters: [LengthLimitingTextInputFormatter(100)],
              validator: _comServidor('sobrenome', AppValidators.maximo(100)),
              onChanged: (_) => _editou('sobrenome'),
              onFieldSubmitted: (_) => _aceitar(),
            ),
            AppReveal(
              child: _aviso == null
                  ? null
                  : Padding(
                      key: ValueKey(_aviso),
                      padding: const EdgeInsets.only(top: AppSpacing.md),
                      child: AppBanner(
                        tone: AppStatusTone.critical,
                        message: _aviso!.mensagem,
                        action: _aviso!.irParaLogin
                            ? TextButton(
                                onPressed: _irParaLogin,
                                child: const Text('Ir para o login'),
                              )
                            : null,
                      ),
                    ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton.icon(
              key: const Key('convite-aceitar'),
              onPressed: _enviando ? null : _aceitar,
              icon: AppBusyIcon(busy: _enviando, icon: Icons.how_to_reg),
              label: Text(_enviando ? 'Aceitando…' : 'Aceitar convite'),
            ),
            if (sessaoAberta) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Você será conectado como a pessoa convidada.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Carregando extends StatelessWidget {
  const _Carregando();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      key: const ValueKey('carregando'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const BrandLoader(size: 120),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Abrindo seu convite…',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Invalido extends StatelessWidget {
  const _Invalido({required this.onLogin});
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppEntrance(
      key: const ValueKey('invalido'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: BrandLogo.ring(
              size: 96,
              child: Icon(
                Icons.link_off,
                size: 36,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Convite inválido ou expirado',
            style: AppBrand.display(theme.textTheme.headlineMedium),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Peça a um administrador da empresa para enviar um novo convite.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton.icon(
            key: const Key('convite-ir-login'),
            onPressed: onLogin,
            icon: const Icon(Icons.login),
            label: const Text('Ir para o login'),
          ),
        ],
      ),
    );
  }
}

/// "Recebi um convite" do login: pede o código que veio no e-mail, confere
/// na API e abre a tela de aceite já com o convite carregado. Serve ao app
/// Android (que não abre o link) e a quando o link falhar.
Future<void> abrirCodigoConvite(
  BuildContext context, {
  EquipeRepository? repository,
}) async {
  final repo = repository ?? EquipeRepository();
  final resultado = await showAppForm<(String, ConvitePublico)>(
    context: context,
    builder: (_) => _CodigoConviteForm(repository: repo),
  );
  if (resultado == null || !context.mounted) return;
  final (token, convite) = resultado;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: AppRoutes.conviteEquipe),
      builder: (_) =>
          ConviteEquipePage(token: token, convite: convite, repository: repo),
    ),
  );
}

/// Aceita o código puro ou o link inteiro do e-mail: quem copia o link
/// costuma colar ele aqui.
@visibleForTesting
String codigoDoConvite(String texto) {
  final limpo = texto.trim();
  final uri = Uri.tryParse(limpo);
  final token = uri?.queryParameters['token'];
  return token != null && token.isNotEmpty ? token : limpo;
}

class _CodigoConviteForm extends StatefulWidget {
  const _CodigoConviteForm({required this.repository});
  final EquipeRepository repository;

  @override
  State<_CodigoConviteForm> createState() => _CodigoConviteFormState();
}

class _CodigoConviteFormState extends State<_CodigoConviteForm> {
  final _formKey = GlobalKey<FormState>();
  final _codigo = TextEditingController();
  bool _enviando = false;
  String? _erroServidor;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _continuar() async {
    if (_enviando) return;
    _erroServidor = null;
    if (!_formKey.currentState!.validate()) return;
    final codigo = codigoDoConvite(_codigo.text);
    setState(() => _enviando = true);
    try {
      final convite = await widget.repository.consultarConvite(codigo);
      if (mounted) Navigator.of(context).pop((codigo, convite));
    } on ApiException catch (error) {
      if (!mounted) return;
      _erroServidor = error.statusCode == 404
          ? 'Código inválido ou expirado.'
          : error.isConnectionProblem
          ? 'Não foi possível concluir. Verifique sua conexão.'
          : error.friendlyMessage;
      _formKey.currentState?.validate();
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppFormDialog(
    title: const Text('Recebi um convite'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cole o código ou o link do convite que chegou no seu e-mail.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            key: const Key('convite-codigo'),
            controller: _codigo,
            autofocus: true,
            enabled: !_enviando,
            autocorrect: false,
            enableSuggestions: false,
            minLines: 1,
            maxLines: 3,
            keyboardType: TextInputType.visiblePassword,
            decoration: InputDecoration(
              labelText: 'Código do convite',
              prefixIcon: const Icon(Icons.key_outlined),
              errorMaxLines: 2,
              suffixIcon: IconButton(
                tooltip: 'Colar',
                icon: const Icon(Icons.content_paste),
                onPressed: _enviando
                    ? null
                    : () async {
                        final data = await Clipboard.getData('text/plain');
                        final texto = data?.text?.trim() ?? '';
                        if (texto.isEmpty) return;
                        _codigo.text = texto;
                        if (_erroServidor != null) {
                          _erroServidor = null;
                          _formKey.currentState?.validate();
                        }
                      },
              ),
            ),
            validator: (v) => (v?.trim().isEmpty ?? true)
                ? 'Informe o código do convite'
                : _erroServidor,
            onChanged: (_) {
              if (_erroServidor == null) return;
              _erroServidor = null;
              _formKey.currentState?.validate();
            },
            onFieldSubmitted: (_) => _continuar(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _enviando ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton.icon(
        key: const Key('convite-continuar'),
        onPressed: _enviando ? null : _continuar,
        icon: AppBusyIcon(busy: _enviando, icon: Icons.arrow_forward),
        label: Text(_enviando ? 'Conferindo…' : 'Continuar'),
      ),
    ],
  );
}
