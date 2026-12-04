import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/formatters/app_validators.dart';
import '../../core/formatters/mask_input_formatter.dart';
import '../../core/formatters/text_input_formatters.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_brand.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/app_feedback.dart';
import '../../core/widgets/brand_backdrop.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/status_badge.dart';
import '../model/api_client.dart';
import '../model/cep_service.dart';
import '../model/cnpj_service.dart';
import '../model/empresa_branding.dart';
import '../model/operational_repository.dart';
import 'scanner_page.dart';
import 'terminal_pairing.dart';

/// Situação da busca do CNPJ na Receita (BrasilAPI).
enum _CnpjStatus { inicial, buscando, encontrado, naoEncontrado, falhou }

/// Cadastro de uma nova Empresa em quatro etapas: você, sua empresa (a
/// partir do CNPJ), onde vai funcionar e a revisão antes de enviar tudo.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    this.repository,
    this.login,
    this.cepService,
    this.cnpjService,
  });
  final OperationalRepository? repository;

  /// Busca do endereço pelo CEP. Padrão: ViaCEP com BrasilAPI de reserva.
  final CepService? cepService;

  /// Busca dos dados da empresa pelo CNPJ. Padrão: BrasilAPI.
  final CnpjService? cnpjService;

  /// Entra como o gestor recém-criado, para parear o Terminal logo após o
  /// cadastro. Padrão: login do painel.
  final Future<void> Function(String cpf, String senha)? login;
  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _form = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  late final OperationalRepository _repository;
  late final CepLookupController _cep;
  late final CnpjService _cnpjService;
  bool _loading = false;
  bool _showPassword = false;
  String? _error;
  int _step = 0;

  /// Sentido da última troca de etapa, para a direção da transição.
  bool _forward = true;

  _CnpjStatus _cnpjStatus = _CnpjStatus.inicial;
  String _cnpjAtual = '';
  int _cnpjConsulta = 0;

  /// Campos que a Receita não trouxe (ou trouxe inválidos): continuam na tela
  /// mesmo com o CNPJ encontrado. Calculado uma vez, para o campo não sumir
  /// enquanto se digita nele.
  Set<String> _faltando = const {};

  /// Abre todos os campos da empresa para correção, mesmo com o CNPJ achado.
  bool _editarEmpresa = false;

  /// Situação do CNPJ diferente de ativa na Receita.
  String? _cnpjAviso;

  static const _steps = ['Você', 'Empresa', 'Local', 'Revisão'];
  static const _reviewStep = 3;
  static const _companyStep = 1;

  /// A senha é criada na primeira etapa; ao sair dela o celular oferece
  /// salvar CPF + senha.
  static const _passwordStep = 0;

  static const _empresaCampos = [
    'razaoSocial',
    'nomeFantasia',
    'empresaEmail',
    'empresaTelefone',
    'cep',
    'numero',
    'logradouro',
    'bairro',
    'cidade',
    'estado',
  ];

  TextEditingController _controller(String key) =>
      _fields.putIfAbsent(key, TextEditingController.new);

  String _value(String key) => _controller(key).text.trim();
  String _digits(String key) => _value(key).replaceAll(RegExp(r'\D'), '');

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? OperationalRepository();
    _cnpjService = widget.cnpjService ?? CnpjService.instance;
    _cep = CepLookupController(
      cep: _controller('cep'),
      logradouro: _controller('logradouro'),
      bairro: _controller('bairro'),
      cidade: _controller('cidade'),
      uf: _controller('estado'),
      service: widget.cepService,
    )..addListener(_onCepStatus);
    _controller('empresaCnpj').addListener(_onCnpjChanged);
  }

  @override
  void dispose() {
    _cep
      ..removeListener(_onCepStatus)
      ..dispose();
    _controller('empresaCnpj').removeListener(_onCnpjChanged);
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onCepStatus() {
    if (mounted) setState(() {});
  }

  // ---- CNPJ -------------------------------------------------------------

  void _onCnpjChanged() {
    final digitos = _digits('empresaCnpj');
    if (digitos == _cnpjAtual) return;
    _cnpjAtual = digitos;
    if (digitos.length == 14 && AppValidators.cnpjValido(digitos)) {
      _buscarCnpj(digitos);
    } else if (_cnpjStatus != _CnpjStatus.inicial) {
      _cnpjConsulta++;
      setState(() {
        _cnpjStatus = _CnpjStatus.inicial;
        _cnpjAviso = null;
      });
    }
  }

  Future<void> _buscarCnpj(String digitos) async {
    final consulta = ++_cnpjConsulta;
    setState(() {
      _cnpjStatus = _CnpjStatus.buscando;
      _cnpjAviso = null;
      _editarEmpresa = false;
    });
    try {
      final dados = await _cnpjService.buscar(digitos);
      if (!mounted || consulta != _cnpjConsulta) return;
      // CNPJ novo, dados novos; o que a Receita não informa fica como está.
      void set(String key, String value) {
        if (value.isNotEmpty) _controller(key).text = value;
      }

      set('razaoSocial', dados.razaoSocial);
      set('nomeFantasia', dados.nomeFantasia);
      set('empresaEmail', dados.email);
      set('empresaTelefone', MaskInputFormatter.phone.apply(dados.telefone));
      set('numero', dados.numero);
      set('logradouro', dados.logradouro);
      set('bairro', dados.bairro);
      set('cidade', dados.cidade);
      set('estado', dados.uf);
      // Por último: o CEP confirma cidade e UF nos Correios.
      set('cep', MaskInputFormatter.cep.apply(dados.cep));
      // Fecha o teclado do CNPJ para o cartão (e o que falta) aparecer todo.
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _cnpjStatus = _CnpjStatus.encontrado;
        _faltando = {
          for (final key in _empresaCampos)
            if (_validatorFor(key)(_controller(key).text) != null) key,
        };
        _cnpjAviso = dados.ativa
            ? null
            : 'Na Receita, este CNPJ está com situação '
                  '"${dados.situacao.toLowerCase()}". Confira antes de seguir.';
      });
    } on CnpjNaoEncontrado {
      if (mounted && consulta == _cnpjConsulta) {
        setState(() => _cnpjStatus = _CnpjStatus.naoEncontrado);
      }
    } catch (_) {
      if (mounted && consulta == _cnpjConsulta) {
        setState(() => _cnpjStatus = _CnpjStatus.falhou);
      }
    }
  }

  // ---- Validações -------------------------------------------------------

  static String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Preencha este campo' : null;

  static String? _email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Preencha este campo';
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)
        ? null
        : 'Digite um e-mail válido';
  }

  static String? _phone(String? value, {bool optional = false}) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return optional ? null : 'Preencha este campo';
    return digits.length >= 10 ? null : 'Digite o telefone com DDD';
  }

  /// Data real e passada no formato `dd/mm/aaaa`, o mesmo que o back lê.
  static bool _validDate(String text) {
    final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(text.trim());
    if (match == null) return false;
    final day = int.parse(match[1]!);
    final month = int.parse(match[2]!);
    final year = int.parse(match[3]!);
    final date = DateTime(year, month, day);
    return date.day == day &&
        date.month == month &&
        year >= 1900 &&
        date.isBefore(DateTime.now());
  }

  static String? _birthDate(String? value) {
    if (value == null || value.trim().isEmpty) return 'Preencha este campo';
    return _validDate(value) ? null : 'Digite uma data válida';
  }

  static String? _password(String? value) {
    final length = value?.length ?? 0;
    if (length == 0) return 'Preencha este campo';
    if (length < 6) return 'Use pelo menos 6 caracteres';
    return length > 72 ? 'Use no máximo 72 caracteres' : null;
  }

  static String? _pairingCode(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return parsePairingCode(value) == null
        ? 'O código tem 8 letras ou números'
        : null;
  }

  static String? _uf(String? value) => (value?.trim().isEmpty ?? true)
      ? 'Preencha este campo'
      : AppValidators.uf(value);

  FormFieldValidator<String> _validatorFor(String key) => switch (key) {
    'empresaEmail' => _email,
    'empresaTelefone' => _phone,
    'cep' => _cep.validator,
    'estado' => _uf,
    _ => _required,
  };

  // ---- Envio ------------------------------------------------------------

  Map<String, dynamic> _payload() {
    final address = {
      'rua': _value('logradouro'),
      'numero': _value('numero'),
      'complemento': '',
      'bairro': _value('bairro'),
      'cidade': _value('cidade'),
      'estado': _value('estado').toUpperCase(),
      'cep': _digits('cep'),
    };
    return {
      'gestor': {
        'nome': _value('gestorNome'),
        'sobrenome': _value('gestorSobrenome'),
        'email': _value('gestorEmail'),
        'senha': _value('gestorSenha'),
        'cpf': _digits('gestorCpf'),
        'telefone': _digits('gestorTelefone'),
        'dataNascimento': _value('gestorNascimento'),
        'roleUser': 'ADMIN',
      },
      'empresa': {
        'razaoSocial': _value('razaoSocial'),
        'nomeFantasia': _value('nomeFantasia'),
        'cnpj': _digits('empresaCnpj'),
        'email': _value('empresaEmail'),
        'telefone': _digits('empresaTelefone'),
        'cep': address['cep'],
        'logradouro': address['rua'],
        'numero': address['numero'],
        'bairro': address['bairro'],
        'cidade': address['cidade'],
        'estado': address['estado'],
      },
      'condominio': {
        'nome': _value('condominioNome'),
        'cnpj': _digits('condominioCnpj'),
        'endereco': address,
      },
      'terminal': {'nome': _value('terminalNome')},
    };
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _repository.onboarding(_payload());
      final pairing = await _pair(result['terminalId']?.toString());
      if (!mounted) return;
      // O envio acabou: o botão para de girar atrás do diálogo.
      setState(() => _loading = false);
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          icon: const AppSuccessMark(),
          title: Text(
            'Cadastro concluído',
            style: AppBrand.display(Theme.of(context).textTheme.titleLarge),
          ),
          content: Text(
            [
              'Empresa, condomínio e Terminal foram criados.',
              ?pairing.message,
            ].join('\n\n'),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Entrar'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (pairing.loggedIn) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.dashboard,
          (_) => false,
        );
      } else {
        Navigator.pop(context);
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

  /// Com código informado, entra como o gestor novo e vincula o equipamento
  /// ao Terminal criado. Falha aqui não desfaz o cadastro: avisa e segue.
  Future<({bool loggedIn, String? message})> _pair(String? terminalId) async {
    final code = parsePairingCode(_value('terminalCodigo'));
    if (code == null || terminalId == null) {
      return (loggedIn: false, message: null);
    }
    try {
      await (widget.login ?? _repository.client.loginAdmin)(
        _digits('gestorCpf'),
        _value('gestorSenha'),
      );
    } catch (_) {
      return (
        loggedIn: false,
        message:
            'Não foi possível parear agora. Entre no painel e pareie em Terminais.',
      );
    }
    await loadBranding();
    try {
      await _repository.parearTerminal(terminalId, code);
      return (loggedIn: true, message: 'O Terminal já está pareado.');
    } catch (error) {
      return (
        loggedIn: true,
        message:
            'O Terminal não foi pareado: ${pairingErrorMessage(error)} '
            'Você pode tentar de novo em Terminais.',
      );
    }
  }

  Future<void> _scanPairingCode() async {
    final raw = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const ScannerPage(
          title: 'Parear Terminal',
          hint: 'Aponte para o QR Code na tela do Terminal',
        ),
      ),
    );
    if (raw == null || !mounted) return;
    final code = parsePairingCode(raw);
    if (code == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Este QR Code não é de pareamento do Terminal.'),
        ),
      );
      return;
    }
    setState(() => _controller('terminalCodigo').text = code);
  }

  void _goTo(int step) => setState(() {
    _forward = step > _step;
    _step = step;
    _error = null;
  });

  void _next() {
    if (_loading) return;
    final valid = _form.currentState!.validate();
    if (_step == _companyStep && _cnpjStatus == _CnpjStatus.buscando) return;
    if (!valid) {
      _mostrarPrimeiroErro();
      return;
    }
    if (_step == _companyStep && _cnpjStatus == _CnpjStatus.inicial) {
      // CNPJ válido mas ainda sem busca (ex.: voltou da revisão e redigitou).
      _buscarCnpj(_digits('empresaCnpj'));
      return;
    }
    // Senha criada: o celular/navegador oferece salvar CPF + senha agora.
    // Na etapa seguinte esses campos já saíram da tela e não seriam salvos.
    if (_step == _passwordStep) TextInput.finishAutofillContext();
    if (_step == _reviewStep) {
      _submit();
    } else {
      _goTo(_step + 1);
    }
  }

  void _back() {
    if (_loading) return;
    if (_step == 0) {
      Navigator.maybePop(context);
    } else {
      _goTo(_step - 1);
    }
  }

  /// Com vários campos por etapa, o erro pode estar fora da tela (ou atrás
  /// do teclado): rola até o primeiro.
  void _mostrarPrimeiroErro() {
    BuildContext? primeiro;
    void visitar(Element element) {
      if (primeiro != null) return;
      if (element is StatefulElement) {
        final state = element.state;
        if (state is FormFieldState && state.hasError) {
          primeiro = element;
          return;
        }
      }
      element.visitChildren(visitar);
    }

    _form.currentContext?.visitChildElements(visitar);
    final alvo = primeiro;
    if (alvo == null) return;
    Scrollable.ensureVisible(
      alvo,
      alignment: 0.2,
      duration: AppMotion.of(context, AppMotion.base),
    );
  }

  // ---- Campos -----------------------------------------------------------

  /// Campo preenchido e arredondado. O primeiro de cada etapa recebe o foco;
  /// o último avança a etapa ao confirmar no teclado.
  Widget _field(
    String key,
    String label, {
    FormFieldValidator<String>? validator = _required,
    String? hint,
    String? helper,
    TextInputType? keyboard,
    TextInputFormatter? mask,
    List<TextInputFormatter> formatters = const [],
    TextCapitalization capitalization = TextCapitalization.none,
    Iterable<String>? autofill,
    bool secret = false,
    Widget? suffix,
    bool first = false,
    bool last = false,
    bool readOnly = false,
    bool autovalidate = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    // Sem linha nem contorno: o rótulo fica dentro do campo e o foco é
    // marcado pela cor do preenchimento.
    final border = UnderlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: BorderSide.none,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: TextFormField(
        key: Key('onboarding-$key'),
        controller: _controller(key),
        autofocus: first,
        readOnly: readOnly,
        autovalidateMode: autovalidate
            ? AutovalidateMode.onUserInteraction
            : null,
        obscureText: secret && !_showPassword,
        keyboardType: keyboard,
        textCapitalization: capitalization,
        autofillHints: autofill,
        inputFormatters: [?mask, ...formatters],
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onFieldSubmitted: last ? (_) => _next() : null,
        style: Theme.of(context).textTheme.titleMedium,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          helperText: helper,
          helperMaxLines: 2,
          errorMaxLines: 2,
          filled: true,
          fillColor: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.error)
                ? scheme.errorContainer.withValues(alpha: .45)
                : states.contains(WidgetState.focused)
                ? scheme.primaryContainer
                : scheme.surfaceContainer,
          ),
          floatingLabelBehavior: FloatingLabelBehavior.auto,
          contentPadding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          border: border,
          enabledBorder: border,
          disabledBorder: border,
          focusedBorder: border,
          errorBorder: border,
          focusedErrorBorder: border,
          suffixIcon: secret
              ? IconButton(
                  tooltip: _showPassword ? 'Esconder senha' : 'Mostrar senha',
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                  icon: Icon(
                    _showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                )
              : suffix,
        ),
        validator: validator,
      ),
    );
  }

  Widget _row(Widget a, Widget b, {int flexA = 1, int flexB = 1}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: flexA, child: a),
      const SizedBox(width: AppSpacing.md),
      Expanded(flex: flexB, child: b),
    ],
  );

  /// Rótulo que agrupa os campos de um mesmo assunto dentro da etapa.
  Widget _group(String text, {bool first = false}) {
    final theme = Theme.of(context);
    return Padding(
      // Mais espaço acima do rótulo que abaixo: ele pertence aos campos
      // que vêm depois, não aos de cima.
      padding: EdgeInsets.only(
        top: first ? 0 : AppSpacing.xl,
        bottom: AppSpacing.sm,
        left: AppSpacing.xs,
      ),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: .5,
        ),
      ),
    );
  }

  static const _spinner = Padding(
    padding: EdgeInsets.all(AppSpacing.md),
    child: SizedBox.square(
      dimension: 20,
      child: CircularProgressIndicator(strokeWidth: 2),
    ),
  );

  // ---- Etapas -----------------------------------------------------------

  (String title, String subtitle) _heading() => switch (_step) {
    0 => ('Sobre você', 'Você será o gestor da Empresa no painel.'),
    1 => (
      'Sua empresa',
      'Digite o CNPJ: buscamos os dados na Receita Federal para você.',
    ),
    2 => (
      'Onde vai funcionar',
      'O primeiro condomínio e o caixa de autoatendimento. Os outros você cadastra depois.',
    ),
    _ => (
      'Tudo certo?',
      'Confira antes de criar. Toque em um item para corrigir.',
    ),
  };

  List<Widget> _stepFields() => switch (_step) {
    0 => _youStep(),
    1 => _companyStepFields(),
    2 => _placeStep(),
    _ => _review(),
  };

  List<Widget> _youStep() => [
    _group('Seus dados', first: true),
    _row(
      // Sem foco automático na primeira tela: quem chega vê a marca e o
      // título antes de o teclado cobrir metade dela.
      _field(
        'gestorNome',
        'Nome',
        capitalization: TextCapitalization.words,
        autofill: const [AutofillHints.givenName],
      ),
      _field(
        'gestorSobrenome',
        'Sobrenome',
        capitalization: TextCapitalization.words,
        autofill: const [AutofillHints.familyName],
      ),
    ),
    _row(
      _field(
        'gestorCpf',
        'CPF',
        keyboard: TextInputType.number,
        mask: MaskInputFormatter.cpf,
        validator: AppValidators.cpf(vazio: 'Preencha este campo'),
        // O CPF é o usuário do login: junto da senha, o gerenciador de
        // senhas salva os dois.
        autofill: const [AutofillHints.username],
      ),
      _field(
        'gestorNascimento',
        'Nascimento',
        hint: 'dd/mm/aaaa',
        keyboard: TextInputType.number,
        mask: MaskInputFormatter.date,
        validator: _birthDate,
      ),
      flexA: 3,
      flexB: 2,
    ),
    _group('Contato'),
    _field(
      'gestorEmail',
      'E-mail',
      keyboard: TextInputType.emailAddress,
      autofill: const [AutofillHints.email],
      validator: _email,
    ),
    _field(
      'gestorTelefone',
      'Celular (opcional)',
      keyboard: TextInputType.phone,
      mask: MaskInputFormatter.phone,
      validator: (value) => _phone(value, optional: true),
    ),
    _group('Acesso ao painel'),
    _field(
      'gestorSenha',
      'Crie uma senha',
      last: true,
      secret: true,
      helper: 'Você entra com o CPF e esta senha. Pelo menos 6 caracteres.',
      validator: _password,
      autofill: const [AutofillHints.newPassword],
    ),
  ];

  String? get _cnpjHelper => switch (_cnpjStatus) {
    _CnpjStatus.inicial => 'Razão social, endereço e contato vêm da Receita.',
    _CnpjStatus.buscando => 'Buscando na Receita Federal…',
    _CnpjStatus.naoEncontrado =>
      'CNPJ não encontrado na Receita. Preencha os dados abaixo.',
    _CnpjStatus.falhou =>
      'Não foi possível consultar o CNPJ agora. Preencha os dados abaixo.',
    _CnpjStatus.encontrado => null,
  };

  List<Widget> _companyStepFields() {
    final found = _cnpjStatus == _CnpjStatus.encontrado;
    final manual =
        _cnpjStatus == _CnpjStatus.naoEncontrado ||
        _cnpjStatus == _CnpjStatus.falhou ||
        (found && _editarEmpresa);
    return [
      _field(
        'empresaCnpj',
        'CNPJ',
        first: true,
        last: !found && !manual,
        keyboard: TextInputType.number,
        mask: MaskInputFormatter.cnpj,
        validator: AppValidators.cnpj(vazio: 'Preencha este campo'),
        helper: _cnpjHelper,
        suffix: _cnpjStatus == _CnpjStatus.buscando
            ? _spinner
            : found
            ? Icon(
                Icons.check_circle,
                color: AppThemeColors.of(context).success,
              )
            : null,
      ),
      if (_cnpjAviso != null)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: AppBanner(
            key: const Key('onboarding-cnpj-aviso'),
            message: _cnpjAviso!,
          ),
        ),
      if (found && !_editarEmpresa) ...[
        _companySummary(),
        if (_faltando.isNotEmpty) ...[
          _group('Complete os dados'),
          for (final key in _empresaCampos)
            if (_faltando.contains(key)) _companyField(key),
        ],
      ],
      if (manual) ...[
        _group('Empresa'),
        _companyField('razaoSocial'),
        _companyField('nomeFantasia'),
        _group('Contato'),
        _companyField('empresaEmail'),
        _companyField('empresaTelefone'),
        _group('Endereço'),
        _row(_companyField('cep'), _companyField('numero'), flexA: 3, flexB: 2),
        _companyField('logradouro'),
        _companyField('bairro'),
        _row(
          _companyField('cidade'),
          _companyField('estado'),
          flexA: 3,
          flexB: 1,
        ),
      ],
    ];
  }

  Widget _companyField(String key) => switch (key) {
    'razaoSocial' => _field(
      key,
      'Razão social',
      capitalization: TextCapitalization.words,
    ),
    'nomeFantasia' => _field(
      key,
      'Nome fantasia',
      helper: 'O nome que aparece no painel.',
      capitalization: TextCapitalization.words,
    ),
    'empresaEmail' => _field(
      key,
      'E-mail da empresa',
      keyboard: TextInputType.emailAddress,
      validator: _email,
    ),
    'empresaTelefone' => _field(
      key,
      'Telefone da empresa',
      keyboard: TextInputType.phone,
      mask: MaskInputFormatter.phone,
      validator: _phone,
    ),
    'cep' => _field(
      key,
      'CEP',
      keyboard: TextInputType.number,
      mask: MaskInputFormatter.cep,
      validator: _cep.validator,
      helper: _cep.helper,
      autovalidate: true,
      suffix: _cep.buscando ? _spinner : null,
    ),
    'numero' => _field(key, 'Número', keyboard: TextInputType.text),
    'logradouro' => _field(
      key,
      'Rua ou avenida',
      capitalization: TextCapitalization.words,
    ),
    'bairro' => _field(key, 'Bairro', capitalization: TextCapitalization.words),
    'cidade' => _field(
      key,
      'Cidade',
      capitalization: TextCapitalization.words,
      readOnly: _cep.enderecoConfirmado,
    ),
    _ => _field(
      'estado',
      'UF',
      readOnly: _cep.enderecoConfirmado,
      capitalization: TextCapitalization.characters,
      formatters: [
        LengthLimitingTextInputFormatter(2),
        const UpperCaseInputFormatter(),
      ],
      validator: _uf,
    ),
  };

  String get _enderecoLinha {
    final rua = [
      _value('logradouro'),
      _value('numero'),
    ].where((p) => p.isNotEmpty).join(', ');
    final cidade = [
      _value('cidade'),
      _value('estado').toUpperCase(),
    ].where((p) => p.isNotEmpty).join('/');
    return [
      rua,
      _value('bairro'),
      cidade,
      if (_value('cep').isNotEmpty) 'CEP ${_value('cep')}',
    ].where((p) => p.isNotEmpty).join(' · ');
  }

  /// Cartão com o que veio da Receita, no lugar de dez campos já preenchidos.
  Widget _companySummary() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fantasia = _value('nomeFantasia');
    final razao = _value('razaoSocial');
    final contato = [
      _value('empresaTelefone'),
      _value('empresaEmail'),
    ].where((p) => p.isNotEmpty).join(' · ');
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
    return Container(
      key: const Key('onboarding-cnpj-resumo'),
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.lg,
      ),
      // Prévia como unidade: o card do sistema, papel com contorno fino.
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Quebra a linha em vez de estourar com fonte grande do sistema;
          // a largura cheia leva o "Editar" para a direita.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const AppStatusBadge(
                  label: 'Encontrado na Receita',
                  tone: AppStatusTone.success,
                  icon: Icons.verified_outlined,
                ),
                TextButton.icon(
                  key: const Key('onboarding-editar-empresa'),
                  onPressed: _loading
                      ? null
                      : () => setState(() => _editarEmpresa = true),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Editar'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fantasia.isEmpty ? razao : fantasia,
                  style: theme.textTheme.titleLarge,
                ),
                if (fantasia.isNotEmpty && razao.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(razao, style: theme.textTheme.bodySmall),
                  ),
                if (_enderecoLinha.isNotEmpty)
                  line(Icons.place_outlined, _enderecoLinha),
                if (contato.isNotEmpty) line(Icons.call_outlined, contato),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _placeStep() {
    final theme = Theme.of(context);
    return [
      _group('Condomínio', first: true),
      _field(
        'condominioNome',
        'Nome do condomínio',
        first: true,
        capitalization: TextCapitalization.words,
      ),
      _field(
        'condominioCnpj',
        'CNPJ do condomínio (opcional)',
        keyboard: TextInputType.number,
        mask: MaskInputFormatter.cnpj,
        validator: AppValidators.cnpj(opcional: true),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xs,
          0,
          AppSpacing.xs,
          AppSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.place_outlined,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Usa o endereço da empresa: $_enderecoLinha',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
      _group('Terminal'),
      _field(
        'terminalNome',
        'Nome do Terminal',
        hint: 'Ex.: Portaria',
        capitalization: TextCapitalization.words,
      ),
      _field(
        'terminalCodigo',
        'Código de pareamento (opcional)',
        last: true,
        hint: 'XXXX-XXXX',
        helper:
            'Com o Terminal ligado, leia o QR Code da tela dele ou digite o código.',
        capitalization: TextCapitalization.characters,
        validator: _pairingCode,
        suffix: IconButton(
          key: const Key('onboarding-scan'),
          tooltip: 'Ler QR Code',
          onPressed: _loading ? null : _scanPairingCode,
          icon: const Icon(Icons.qr_code_scanner),
        ),
      ),
    ];
  }

  List<Widget> _review() {
    Widget item(
      String id,
      IconData icon,
      String title,
      String meta,
      int step,
    ) => AppListRow(
      key: Key('onboarding-review-$id'),
      leading: AppIconWell(icon),
      title: title,
      meta: meta,
      dense: true,
      trailing: const Icon(Icons.edit_outlined, size: 20),
      onTap: _loading ? null : () => _goTo(step),
    );
    final fantasia = _value('nomeFantasia');
    return [
      item(
        'gestor',
        Icons.person_outline,
        '${_value('gestorNome')} ${_value('gestorSobrenome')}',
        'Gestor · CPF ${_value('gestorCpf')} · ${_value('gestorEmail')}',
        0,
      ),
      item(
        'empresa',
        Icons.business_outlined,
        fantasia.isEmpty ? _value('razaoSocial') : fantasia,
        '${_value('razaoSocial')} · CNPJ ${_value('empresaCnpj')}',
        1,
      ),
      item('endereco', Icons.place_outlined, _enderecoLinha, 'Endereço', 1),
      item(
        'condominio',
        Icons.apartment_outlined,
        _value('condominioNome'),
        'Primeiro condomínio',
        2,
      ),
      item(
        'terminal',
        Icons.desktop_windows_outlined,
        _value('terminalNome'),
        parsePairingCode(_value('terminalCodigo')) == null
            ? 'Primeiro Terminal · parear depois'
            : 'Primeiro Terminal · código ${_value('terminalCodigo')}',
        2,
      ),
    ];
  }

  // ---- Tela -------------------------------------------------------------

  /// A partir desta largura a marca sai do topo e vira um painel lateral.
  static const _wideBreakpoint = 840.0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Form(
      key: _form,
      // Sair do cadastro no meio não salva nada no gerenciador.
      child: AutofillGroup(
        onDisposeAction: AutofillContextAction.cancel,
        child: BrandBackdrop(
          child: LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth >= _wideBreakpoint
                ? _wideLayout()
                : _mobileLayout(),
          ),
        ),
      ),
    ),
  );

  /// Celular: faixa de marca no topo e a etapa numa folha que sobe por cima.
  Widget _mobileLayout() {
    final scheme = Theme.of(context).colorScheme;
    // Com o teclado aberto, o título recolhe: as etapas no topo já dizem
    // onde se está, e os campos ganham a altura.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xs,
              AppSpacing.xs,
              AppSpacing.lg,
              0,
            ),
            child: Row(
              children: [
                _backButton(onBrand: true),
                const Spacer(),
                const BrandLogo(size: 36, onDark: true),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.sm,
              AppSpacing.xl,
              0,
            ),
            child: _StepIndicator(labels: _steps, current: _step),
          ),
          AnimatedSize(
            duration: AppMotion.of(context, AppMotion.base),
            curve: AppMotion.enter,
            alignment: Alignment.topCenter,
            child: keyboard
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.xl,
                      AppSpacing.xl,
                      0,
                    ),
                    child: _animatedStep(_headingBlock(onBrand: true)),
                  ),
          ),
          SizedBox(height: keyboard ? AppSpacing.lg : AppSpacing.xl),
          Expanded(
            child: Material(
              color: scheme.surface,
              clipBehavior: Clip.antiAlias,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(AppRadius.xl),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.xl,
                          AppSpacing.xl,
                          AppSpacing.xl,
                          AppSpacing.lg,
                        ),
                        child: _animatedStep(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _stepFields(),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl,
                        0,
                        AppSpacing.xl,
                        AppSpacing.lg,
                      ),
                      child: _actions(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Desktop e web larga: a marca e a lista de etapas num painel à esquerda,
  /// a etapa numa coluna de leitura à direita.
  Widget _wideLayout() {
    final theme = Theme.of(context);
    const onBrand = Colors.white;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 380,
          child: SafeArea(
            right: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _backButton(onBrand: true),
                  const SizedBox(height: AppSpacing.xl),
                  const Padding(
                    padding: EdgeInsets.only(left: AppSpacing.sm),
                    child: BrandLogo(size: 72, onDark: true),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cadastre sua empresa',
                          style: AppBrand.display(
                            theme.textTheme.headlineMedium,
                          )?.copyWith(color: onBrand, height: 1.1),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Você, a empresa e onde o primeiro mercado vai funcionar.',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: onBrand.withValues(alpha: .8),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.section),
                        _StepList(labels: _steps, current: _step),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: ColoredBox(
            color: theme.colorScheme.surface,
            child: SafeArea(
              left: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.xl,
                            AppSpacing.section,
                            AppSpacing.xl,
                            AppSpacing.lg,
                          ),
                          child: _animatedStep(
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _headingBlock(onBrand: false),
                                const SizedBox(height: AppSpacing.xl),
                                ..._stepFields(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.xl,
                          0,
                          AppSpacing.xl,
                          AppSpacing.xl,
                        ),
                        child: _actions(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _backButton({required bool onBrand}) => IconButton(
    tooltip: _step == 0 ? 'Voltar ao login' : 'Voltar',
    onPressed: _loading ? null : _back,
    color: onBrand ? Colors.white : null,
    icon: const Icon(Icons.arrow_back),
  );

  /// Título da etapa no itálico de marca, com o subtítulo.
  Widget _headingBlock({required bool onBrand}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (title, subtitle) = _heading();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: AppBrand.display(theme.textTheme.headlineMedium)?.copyWith(
            color: onBrand ? Colors.white : scheme.onSurface,
            height: 1.1,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          subtitle,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: onBrand
                ? Colors.white.withValues(alpha: .8)
                : scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// A etapa nova entra do lado para onde se avança.
  Widget _animatedStep(Widget child) => AnimatedSwitcher(
    duration: AppMotion.of(context, AppMotion.base),
    switchInCurve: AppMotion.enter,
    switchOutCurve: AppMotion.exit,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [...previous, ?current],
    ),
    transitionBuilder: (child, animation) {
      final entering = child.key == ValueKey(_step);
      final from = (_forward ? 1 : -1) * (entering ? 1 : -1);
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: Offset(.06 * from, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      );
    },
    child: KeyedSubtree(key: ValueKey(_step), child: child),
  );

  Widget _actions() {
    final theme = Theme.of(context);
    final review = _step == _reviewStep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppReveal(
          child: _error == null
              ? null
              : Padding(
                  key: ValueKey(_error),
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: AppBanner(
                    tone: AppStatusTone.critical,
                    message: _error!,
                  ),
                ),
        ),
        FilledButton.icon(
          key: const Key('onboarding-next'),
          onPressed: _loading ? null : _next,
          iconAlignment: IconAlignment.end,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            shape: const StadiumBorder(),
            textStyle: theme.textTheme.titleMedium,
          ),
          icon: AppBusyIcon(
            busy: _loading,
            icon: review ? Icons.check : Icons.arrow_forward,
          ),
          label: Text(
            _loading
                ? 'Criando…'
                : review
                ? 'Criar empresa'
                : 'Continuar',
          ),
        ),
      ],
    );
  }
}

/// Etapas nomeadas sobre a faixa de marca: feitas e atual em branco cheio,
/// as próximas apagadas.
class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.labels, required this.current});
  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = AppMotion.of(context, AppMotion.base);
    const white = Colors.white;
    return Semantics(
      label: 'Etapa ${current + 1} de ${labels.length}: ${labels[current]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: duration,
                    curve: AppMotion.enter,
                    height: 4,
                    decoration: BoxDecoration(
                      color: white.withValues(alpha: i <= current ? 1 : .25),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: white.withValues(
                        alpha: i == current
                            ? 1
                            : i < current
                            ? .75
                            : .55,
                      ),
                      fontWeight: i == current ? FontWeight.w700 : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Lista vertical das etapas no painel de marca do desktop: número na
/// próxima, check na feita, a atual em destaque.
class _StepList extends StatelessWidget {
  const _StepList({required this.labels, required this.current});
  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = AppMotion.of(context, AppMotion.base);
    const white = Colors.white;
    return Semantics(
      label: 'Etapa ${current + 1} de ${labels.length}: ${labels[current]}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0)
              Container(
                margin: const EdgeInsets.only(left: 15),
                width: 2,
                height: AppSpacing.xl,
                color: white.withValues(alpha: i <= current ? .7 : .2),
              ),
            Row(
              children: [
                AnimatedContainer(
                  duration: duration,
                  curve: AppMotion.enter,
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= current ? white : Colors.transparent,
                    border: Border.all(
                      color: white.withValues(alpha: i <= current ? 1 : .4),
                      width: 1.5,
                    ),
                  ),
                  child: i < current
                      ? const Icon(Icons.check, size: 18, color: AppBrand.navy)
                      : Text(
                          '${i + 1}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: i == current
                                ? AppBrand.navy
                                : white.withValues(alpha: .7),
                          ),
                        ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  labels[i],
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: white.withValues(
                      alpha: i == current
                          ? 1
                          : i < current
                          ? .8
                          : .55,
                    ),
                    fontWeight: i == current ? FontWeight.w700 : null,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
