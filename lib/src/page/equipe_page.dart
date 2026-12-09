import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/formatters/app_formatters.dart';
import '../../core/formatters/app_validators.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/app_entrance.dart';
import '../../core/widgets/app_feedback.dart';
import '../../core/widgets/app_form_dialog.dart';
import '../../core/widgets/app_refresh.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/status_badge.dart';
import '../model/api_client.dart';
import '../model/equipe.dart';
import '../model/equipe_repository.dart';

/// Quem acessa o painel da Empresa. ADMIN convida, troca papel e
/// desativa; GERENTE só consulta (o backend recusa o resto de todo jeito).
class EquipePage extends StatefulWidget {
  const EquipePage({super.key, this.repository, this.now});
  final EquipeRepository? repository;

  /// Relógio dos testes, para o "último acesso" relativo.
  final DateTime Function()? now;

  @override
  State<EquipePage> createState() => _EquipePageState();
}

class _EquipePageState extends State<EquipePage> {
  late final EquipeRepository _repository =
      widget.repository ?? EquipeRepository();
  List<MembroEquipe> _membros = const [];
  List<ConviteEquipe> _convites = const [];
  bool _loading = true;
  String? _error;

  /// Linha com ação em andamento: o menu dela fica desabilitado.
  String? _ocupado;

  bool get _admin => _repository.souAdmin;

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
        _repository.membros(),
        if (_admin) _repository.convitesPendentes(),
      ]);
      if (!mounted) return;
      setState(() {
        _membros = results[0] as List<MembroEquipe>;
        _convites = _admin ? results[1] as List<ConviteEquipe> : const [];
      });
    } catch (error) {
      if (mounted) setState(() => _error = equipeErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _recarregarConvites() async {
    try {
      final convites = await _repository.convitesPendentes();
      if (mounted) setState(() => _convites = convites);
    } catch (_) {
      // A lista antiga continua; "Atualizar" tenta de novo.
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  bool _souEu(MembroEquipe membro) {
    final user = _repository.client.authenticatedUser;
    final id = _repository.meuId;
    if (id != null && id == membro.id) return true;
    final email = user?['email']?.toString().toLowerCase();
    return email != null && email == membro.email.toLowerCase();
  }

  // ---------------------------------------------------------------- membros

  Future<void> _acao(MembroEquipe membro, _AcaoMembro acao) async {
    final ok = await _confirmar(
      titulo: acao.titulo(membro),
      mensagem: acao.mensagem(membro),
      botao: acao.botao,
      destrutiva: acao == _AcaoMembro.desativar,
    );
    if (ok != true || !mounted) return;
    setState(() => _ocupado = membro.id);
    try {
      final atualizado = await switch (acao) {
        _AcaoMembro.trocarPapel => _repository.alterar(
          membro.id,
          papel: membro.papel.oposto,
        ),
        _AcaoMembro.desativar => _repository.alterar(membro.id, ativo: false),
        _AcaoMembro.reativar => _repository.alterar(membro.id, ativo: true),
      };
      if (!mounted) return;
      setState(() {
        _membros = [
          for (final m in _membros) m.id == atualizado.id ? atualizado : m,
        ];
      });
      _snack(acao.sucesso(atualizado));
    } catch (error) {
      if (!mounted) return;
      _snack(equipeErrorMessage(error));
      if (error is ApiException && error.code == 'STAFF_MEMBER_NOT_FOUND') {
        await _load();
      }
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
  }

  Future<bool?> _confirmar({
    required String titulo,
    required InlineSpan mensagem,
    required String botao,
    bool destrutiva = false,
  }) => showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Text(titulo),
        content: Text.rich(mensagem),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: destrutiva
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(botao),
          ),
        ],
      );
    },
  );

  // --------------------------------------------------------------- convites

  Future<void> _convidar() async {
    await showAppForm<void>(
      context: context,
      builder: (_) => _ConviteForm(repository: _repository),
    );
    if (mounted) await _recarregarConvites();
  }

  Future<void> _reenviar(ConviteEquipe convite) async {
    setState(() => _ocupado = convite.id);
    try {
      final novo = await _repository.convidar(
        nome: convite.nome,
        email: convite.email,
        papel: convite.papel,
      );
      if (!mounted) return;
      setState(() => _ocupado = null);
      await showAppForm<void>(
        context: context,
        builder: (_) => _ConviteForm(repository: _repository, criado: novo),
      );
    } catch (error) {
      if (mounted) _snack(equipeErrorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _ocupado = null);
        await _recarregarConvites();
      }
    }
  }

  Future<void> _cancelar(ConviteEquipe convite) async {
    final ok = await _confirmar(
      titulo: 'Cancelar convite?',
      mensagem: TextSpan(
        children: [
          const TextSpan(text: 'Cancelar o convite de '),
          TextSpan(
            text: convite.email,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const TextSpan(text: '? O link deixará de funcionar.'),
        ],
      ),
      botao: 'Cancelar convite',
      destrutiva: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _ocupado = convite.id);
    try {
      await _repository.cancelarConvite(convite.id);
      if (!mounted) return;
      setState(
        () => _convites = [
          for (final c in _convites)
            if (c.id != convite.id) c,
        ],
      );
      _snack('Convite de ${convite.email} cancelado.');
    } catch (error) {
      if (!mounted) return;
      _snack(equipeErrorMessage(error));
      if (error is ApiException &&
          (error.code == 'STAFF_INVITATION_NOT_PENDING' ||
              error.code == 'STAFF_INVITATION_NOT_FOUND')) {
        await _recarregarConvites();
      }
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AppRefreshIndicator(
      onRefresh: _load,
      child: ListView(
        children: [
          AppContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppPageHeader(
                  title: 'Equipe',
                  subtitle: _admin
                      ? 'Quem acessa o painel da Empresa. Convide gerentes e '
                            'administradores e controle o acesso de cada um.'
                      : 'Quem acessa o painel da Empresa. Só um administrador '
                            'pode convidar pessoas ou alterar acessos.',
                  onRefresh: _load,
                  refreshing: _loading,
                  actions: [
                    if (_admin)
                      FilledButton.icon(
                        key: const Key('equipe-convidar'),
                        onPressed: _convidar,
                        icon: const Icon(Icons.person_add_alt_1_outlined),
                        label: const Text('Convidar'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxl),
                if (_loading && _membros.isEmpty)
                  const AppLoadingState(
                    label: 'Carregando equipe…',
                    inline: true,
                  )
                else if (_error != null && _membros.isEmpty)
                  AppErrorState(
                    title: 'Não foi possível carregar a equipe',
                    message: _error!,
                    onRetry: _load,
                  )
                else ...[
                  AppSectionTitle('Membros', subtitle: _contagem(_membros)),
                  if (AppBreakpoints.isMobile(context))
                    for (final (i, membro) in _membros.indexed)
                      _MembroRow(
                        membro: membro,
                        entranceIndex: i,
                        eu: _souEu(membro),
                        ultimoAcesso: _ultimoAcesso(membro.ultimoLogin),
                        acoes: _menu(membro),
                      )
                  else
                    _MembrosTable(
                      membros: _membros,
                      souEu: _souEu,
                      ultimoAcesso: (m) => _ultimoAcesso(m.ultimoLogin),
                      acoes: _menu,
                      mostrarAcoes: _admin,
                    ),
                  if (_admin && _convites.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xxl),
                    AppSectionTitle(
                      'Convites pendentes',
                      subtitle:
                          'O link de cada convite só aparece quando ele é '
                          'enviado. Para mandar de novo, use “Reenviar”.',
                    ),
                    for (final (i, convite) in _convites.indexed)
                      _ConviteRow(
                        convite: convite,
                        entranceIndex: i,
                        ocupado: _ocupado == convite.id,
                        compacto: AppBreakpoints.isMobile(context),
                        onReenviar: () => _reenviar(convite),
                        onCancelar: () => _cancelar(convite),
                      ),
                  ],
                ],
                const SizedBox(height: 88),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// Menu "⋯" do membro; nulo para GERENTE e para a própria linha.
  Widget? _menu(MembroEquipe membro) {
    if (!_admin || _souEu(membro)) return null;
    final ocupado = _ocupado == membro.id;
    if (ocupado) {
      return const SizedBox.square(
        dimension: 48,
        child: Center(
          child: SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return PopupMenuButton<_AcaoMembro>(
      key: Key('equipe-acoes-${membro.id}'),
      tooltip: 'Ações de ${membro.nome}',
      icon: const Icon(Icons.more_horiz),
      onSelected: (acao) => _acao(membro, acao),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: _AcaoMembro.trocarPapel,
          child: Text('Tornar ${membro.papel.oposto.label}'),
        ),
        PopupMenuItem(
          value: membro.ativo ? _AcaoMembro.desativar : _AcaoMembro.reativar,
          child: Text(membro.ativo ? 'Desativar acesso' : 'Reativar acesso'),
        ),
      ],
    );
  }

  String _ultimoAcesso(DateTime? quando) {
    if (quando == null) return 'Nunca acessou';
    final agora = (widget.now ?? DateTime.now)().toUtc();
    final diff = agora.difference(quando);
    if (diff.inMinutes < 1) return 'agora mesmo';
    if (diff.inMinutes < 60) return 'há ${diff.inMinutes} min';
    if (diff.inHours < 24) {
      return diff.inHours == 1 ? 'há 1 hora' : 'há ${diff.inHours} horas';
    }
    if (diff.inDays < 30) {
      return diff.inDays == 1 ? 'há 1 dia' : 'há ${diff.inDays} dias';
    }
    return 'em ${AppFormatters.dateTime(quando).split(' ').first}';
  }
}

String _contagem(List<MembroEquipe> membros) {
  final ativos = membros.where((m) => m.ativo).length;
  final total = membros.length == 1 ? '1 pessoa' : '${membros.length} pessoas';
  return ativos == membros.length ? total : '$total · $ativos com acesso ativo';
}

enum _AcaoMembro {
  trocarPapel,
  desativar,
  reativar;

  String get botao => switch (this) {
    _AcaoMembro.trocarPapel => 'Confirmar',
    _AcaoMembro.desativar => 'Desativar',
    _AcaoMembro.reativar => 'Reativar',
  };

  String titulo(MembroEquipe m) => switch (this) {
    _AcaoMembro.trocarPapel => 'Tornar ${m.papel.oposto.label}?',
    _AcaoMembro.desativar => 'Desativar acesso?',
    _AcaoMembro.reativar => 'Reativar acesso?',
  };

  InlineSpan mensagem(MembroEquipe m) {
    final nome = TextSpan(
      text: m.nomeCompleto,
      style: const TextStyle(fontWeight: FontWeight.w700),
    );
    return TextSpan(
      children: switch (this) {
        _AcaoMembro.desativar => [
          const TextSpan(text: 'Desativar o acesso de '),
          nome,
          const TextSpan(text: '? A pessoa sai do painel imediatamente.'),
        ],
        _AcaoMembro.reativar => [
          nome,
          const TextSpan(
            text: ' volta a entrar no painel com o CPF e a senha de sempre.',
          ),
        ],
        _AcaoMembro.trocarPapel when m.papel == PapelEquipe.admin => [
          nome,
          const TextSpan(
            text: ' deixará de poder convidar e gerenciar a equipe.',
          ),
        ],
        _AcaoMembro.trocarPapel => [
          nome,
          const TextSpan(
            text:
                ' passará a poder convidar pessoas e alterar o acesso de '
                'qualquer membro da equipe.',
          ),
        ],
      },
    );
  }

  String sucesso(MembroEquipe m) => switch (this) {
    _AcaoMembro.trocarPapel => '${m.nome} agora é ${m.papel.label}.',
    _AcaoMembro.desativar => 'Acesso de ${m.nome} desativado.',
    _AcaoMembro.reativar => 'Acesso de ${m.nome} reativado.',
  };
}

AppStatusBadge _papelBadge(PapelEquipe papel) => AppStatusBadge(
  label: papel.label,
  tone: papel == PapelEquipe.admin ? AppStatusTone.info : AppStatusTone.neutral,
);

AppStatusBadge _situacaoBadge(bool ativo) => AppStatusBadge(
  label: ativo ? 'Ativo' : 'Inativo',
  tone: ativo ? AppStatusTone.success : AppStatusTone.neutral,
);

const _vocePill = AppStatusBadge(label: 'Você', tone: AppStatusTone.info);

/// Celular: a pessoa como linha plana, com papel, situação e último acesso.
class _MembroRow extends StatelessWidget {
  const _MembroRow({
    required this.membro,
    required this.entranceIndex,
    required this.eu,
    required this.ultimoAcesso,
    required this.acoes,
  });

  final MembroEquipe membro;
  final int entranceIndex;
  final bool eu;
  final String ultimoAcesso;
  final Widget? acoes;

  @override
  Widget build(BuildContext context) => AppEntrance(
    index: entranceIndex,
    child: DecoratedBox(
      key: Key('membro-${membro.id}'),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppListRow(
            showDivider: false,
            muted: !membro.ativo,
            leading: _Iniciais(membro: membro),
            title: membro.nomeCompleto,
            meta: '${membro.email}\nÚltimo acesso: $ultimoAcesso',
            trailing: acoes,
          ),
          // As pílulas ficam alinhadas ao texto, abaixo do ícone.
          Padding(
            padding: const EdgeInsets.only(
              left: 40 + AppSpacing.md,
              bottom: AppSpacing.md,
            ),
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (eu) _vocePill,
                _papelBadge(membro.papel),
                if (!membro.ativo) _situacaoBadge(false),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Iniciais extends StatelessWidget {
  const _Iniciais({required this.membro});
  final MembroEquipe membro;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final partes = membro.nomeCompleto
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final iniciais = [
      if (partes.isNotEmpty) partes.first[0],
      if (partes.length > 1) partes.last[0],
    ].join().toUpperCase();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        iniciais,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: membro.ativo ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Tablet e desktop: tabela plana.
class _MembrosTable extends StatelessWidget {
  const _MembrosTable({
    required this.membros,
    required this.souEu,
    required this.ultimoAcesso,
    required this.acoes,
    required this.mostrarAcoes,
  });

  final List<MembroEquipe> membros;
  final bool mostrarAcoes;
  final bool Function(MembroEquipe) souEu;
  final String Function(MembroEquipe) ultimoAcesso;
  final Widget? Function(MembroEquipe) acoes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return AppTable(
      columns: [
        const DataColumn(label: Text('Nome')),
        const DataColumn(label: Text('E-mail')),
        const DataColumn(label: Text('Papel')),
        const DataColumn(label: Text('Situação')),
        const DataColumn(label: Text('Último acesso')),
        // GERENTE só consulta: sem coluna de ações vazia.
        if (mostrarAcoes) const DataColumn(label: Text('Ações')),
      ],
      rows: [
        for (final membro in membros)
          DataRow(
            key: ValueKey('membro-${membro.id}'),
            cells: [
              DataCell(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      membro.nomeCompleto,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: membro.ativo ? null : muted,
                      ),
                    ),
                    if (souEu(membro)) ...[
                      const SizedBox(width: AppSpacing.sm),
                      _vocePill,
                    ],
                  ],
                ),
              ),
              DataCell(Text(membro.email, style: TextStyle(color: muted))),
              DataCell(_papelBadge(membro.papel)),
              DataCell(_situacaoBadge(membro.ativo)),
              DataCell(
                Text(
                  ultimoAcesso(membro),
                  style: TextStyle(
                    color: membro.ultimoLogin == null ? muted : null,
                  ),
                ),
              ),
              if (mostrarAcoes)
                DataCell(acoes(membro) ?? const SizedBox.shrink()),
            ],
          ),
      ],
    );
  }
}

class _ConviteRow extends StatelessWidget {
  const _ConviteRow({
    required this.convite,
    required this.entranceIndex,
    required this.ocupado,
    required this.compacto,
    required this.onReenviar,
    required this.onCancelar,
  });

  final ConviteEquipe convite;
  final int entranceIndex;
  final bool ocupado, compacto;
  final VoidCallback onReenviar, onCancelar;

  @override
  Widget build(BuildContext context) {
    final Widget acoes;
    if (ocupado) {
      acoes = const SizedBox.square(
        dimension: 48,
        child: Center(
          child: SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    } else if (compacto) {
      acoes = PopupMenuButton<VoidCallback>(
        key: Key('convite-acoes-${convite.id}'),
        tooltip: 'Ações do convite',
        icon: const Icon(Icons.more_horiz),
        onSelected: (acao) => acao(),
        itemBuilder: (_) => [
          PopupMenuItem(value: onReenviar, child: const Text('Reenviar')),
          PopupMenuItem(
            value: onCancelar,
            child: const Text('Cancelar convite'),
          ),
        ],
      );
    } else {
      acoes = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton.icon(
            key: Key('convite-reenviar-${convite.id}'),
            onPressed: onReenviar,
            icon: const Icon(Icons.send_outlined, size: 18),
            label: const Text('Reenviar'),
          ),
          TextButton(
            key: Key('convite-cancelar-${convite.id}'),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: onCancelar,
            child: const Text('Cancelar convite'),
          ),
        ],
      );
    }
    return AppListRow(
      key: Key('convite-${convite.id}'),
      entranceIndex: entranceIndex,
      leading: const AppIconWell(Icons.mark_email_unread_outlined),
      title: convite.nome,
      meta:
          '${convite.email} · ${convite.papel.label}\n'
          'Expira em ${AppFormatters.dateTime(convite.expiresAt)}',
      trailing: acoes,
    );
  }
}

// ----------------------------------------------------------------- convidar

/// Formulário de convite que, depois do envio, vira a confirmação com o
/// link (a única vez em que ele existe). Com [criado], já abre confirmado.
class _ConviteForm extends StatefulWidget {
  const _ConviteForm({required this.repository, this.criado});
  final EquipeRepository repository;
  final ConviteEquipe? criado;

  @override
  State<_ConviteForm> createState() => _ConviteFormState();
}

class _ConviteFormState extends State<_ConviteForm> {
  final _formKey = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _email = TextEditingController();
  PapelEquipe _papel = PapelEquipe.gerente;
  bool _enviando = false;
  bool _tentouEnviar = false;
  late ConviteEquipe? _criado = widget.criado;
  final _errosServidor = <String, String>{};
  String? _erroGeral;

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _nome.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_enviando) return;
    if (!_tentouEnviar) setState(() => _tentouEnviar = true);
    _errosServidor.clear();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _enviando = true;
      _erroGeral = null;
    });
    try {
      final criado = await widget.repository.convidar(
        nome: _nome.text.trim(),
        email: _email.text.trim(),
        papel: _papel,
      );
      if (mounted) setState(() => _criado = criado);
    } on ApiException catch (error) {
      if (!mounted) return;
      switch (error.code) {
        case 'STAFF_ALREADY_MEMBER':
          _errosServidor['email'] = 'Este e-mail já é de alguém da equipe.';
        case 'STAFF_ROLE_INVALID':
          _errosServidor['papel'] = 'Escolha Gerente ou Administrador.';
        case 'VALIDATION_ERROR':
          for (final campo in const ['nome', 'email', 'papel']) {
            final mensagem = error.fieldError(campo);
            if (mensagem != null) _errosServidor[campo] = mensagem;
          }
          if (_errosServidor.isEmpty) _erroGeral = error.friendlyMessage;
        default:
          _erroGeral = equipeErrorMessage(error);
      }
      setState(() {});
      _formKey.currentState?.validate();
    } catch (error) {
      if (mounted) setState(() => _erroGeral = equipeErrorMessage(error));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  void _editou(String campo) {
    if (_errosServidor.remove(campo) != null) {
      _formKey.currentState?.validate();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final criado = _criado;
    if (criado != null) return _Confirmacao(convite: criado);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final erroPapel = _errosServidor['papel'];
    return AppFormDialog(
      title: const Text('Convidar para a equipe'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          autovalidateMode: _tentouEnviar
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'A pessoa recebe um e-mail com o link para criar a senha e '
                'entrar no painel.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('convite-nome'),
                controller: _nome,
                autofocus: true,
                enabled: !_enviando,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Nome'),
                inputFormatters: [LengthLimitingTextInputFormatter(100)],
                validator: (v) =>
                    AppValidators.todos([
                      AppValidators.obrigatorio('Informe o nome'),
                      AppValidators.maximo(100),
                    ])(v) ??
                    _errosServidor['nome'],
                onChanged: (_) => _editou('nome'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: const Key('convite-email'),
                controller: _email,
                enabled: !_enviando,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(labelText: 'E-mail'),
                inputFormatters: [LengthLimitingTextInputFormatter(180)],
                validator: (v) {
                  final texto = v?.trim() ?? '';
                  if (texto.isEmpty) return 'Informe o e-mail';
                  if (texto.length > 180) {
                    return 'Use no máximo 180 caracteres';
                  }
                  if (!_emailRegex.hasMatch(texto)) {
                    return 'Digite um e-mail válido';
                  }
                  return _errosServidor['email'];
                },
                onChanged: (_) => _editou('email'),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Papel',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: erroPapel == null ? null : scheme.error,
                ),
              ),
              RadioGroup<PapelEquipe>(
                groupValue: _papel,
                onChanged: (papel) {
                  if (_enviando || papel == null) return;
                  setState(() => _papel = papel);
                  _editou('papel');
                },
                child: Column(
                  children: [
                    for (final papel in const [
                      PapelEquipe.gerente,
                      PapelEquipe.admin,
                    ])
                      RadioListTile<PapelEquipe>(
                        key: Key('convite-papel-${papel.api}'),
                        value: papel,
                        enabled: !_enviando,
                        contentPadding: EdgeInsets.zero,
                        title: Text(papel.label),
                        subtitle: Text(papel.descricao),
                      ),
                  ],
                ),
              ),
              if (erroPapel != null)
                Text(
                  erroPapel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                  ),
                ),
              AppReveal(
                child: _erroGeral == null
                    ? null
                    : Padding(
                        key: ValueKey(_erroGeral),
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: AppBanner(
                          tone: AppStatusTone.critical,
                          message: _erroGeral!,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _enviando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          key: const Key('convite-enviar'),
          onPressed: _enviando ? null : _enviar,
          icon: AppBusyIcon(busy: _enviando, icon: Icons.send_outlined),
          label: Text(_enviando ? 'Enviando…' : 'Enviar convite'),
        ),
      ],
    );
  }
}

class _Confirmacao extends StatelessWidget {
  const _Confirmacao({required this.convite});
  final ConviteEquipe convite;


  Future<void> _compartilhar(BuildContext context, String link) async {
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        subject: 'Convite para a equipe',
        text:
            'Olá, ${convite.nome}! Você foi convidado para a equipe no '
            'Painel 24/7. Abra o link para criar sua senha: $link',
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final link = convite.link;
    final codigo = link == null ? convite.token : null;
    final negrito = theme.textTheme.bodyLarge?.copyWith(
      fontWeight: FontWeight.w700,
    );
    // Compartilhar abre a folha nativa; na web de computador não há uma.
    final podeCompartilhar = !kIsWeb || AppBreakpoints.isMobile(context);
    return AppFormDialog(
      key: const Key('convite-confirmacao'),
      title: Row(
        children: [
          Icon(
            Icons.mark_email_read_outlined,
            color: AppThemeColors.of(context).success,
          ),
          const SizedBox(width: AppSpacing.sm),
          const Flexible(child: Text('Convite enviado')),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                style: theme.textTheme.bodyLarge,
                children: [
                  const TextSpan(text: 'Convite enviado para '),
                  TextSpan(text: convite.email, style: negrito),
                  TextSpan(
                    text:
                        '. Válido até '
                        '${AppFormatters.dateTime(convite.expiresAt)}.',
                  ),
                ],
              ),
            ),
            if (link != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Se o e-mail não chegar, mande o link por outro canal, como o '
                'WhatsApp.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: const Key('convite-link'),
                initialValue: link,
                readOnly: true,
                maxLines: 2,
                minLines: 1,
                style: theme.textTheme.bodyMedium,
                decoration: const InputDecoration(labelText: 'Link do convite'),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  _BotaoCopiar(
                    key: const Key('convite-copiar-link'),
                    texto: link,
                    rotulo: 'Copiar link',
                  ),
                  if (podeCompartilhar)
                    Builder(
                      builder: (buttonContext) => OutlinedButton.icon(
                        key: const Key('convite-compartilhar'),
                        onPressed: () => _compartilhar(buttonContext, link),
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: const Text('Compartilhar'),
                      ),
                    ),
                ],
              ),
            ] else if (codigo != null) ...[
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                key: const Key('convite-token'),
                initialValue: codigo,
                readOnly: true,
                maxLines: 2,
                minLines: 1,
                decoration: const InputDecoration(
                  labelText: 'Código do convite',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: _BotaoCopiar(
                  key: const Key('convite-copiar-codigo'),
                  texto: codigo,
                  rotulo: 'Copiar código',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Peça para a pessoa usar “Recebi um convite” na tela de login.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Guarde agora: o link não aparece de novo. Para reenviar, '
              'convide o mesmo e-mail outra vez; o convite anterior é '
              'cancelado.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('convite-concluir'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Concluir'),
        ),
      ],
    );
  }
}

/// Copia e confirma no próprio botão. Sem snackbar: no Android 13+ o sistema
/// já mostra o aviso de área de transferência, e dois avisos para um toque
/// é ruído.
class _BotaoCopiar extends StatefulWidget {
  const _BotaoCopiar({super.key, required this.texto, required this.rotulo});
  final String texto, rotulo;

  @override
  State<_BotaoCopiar> createState() => _BotaoCopiarState();
}

class _BotaoCopiarState extends State<_BotaoCopiar> {
  bool _copiado = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: widget.texto));
    if (!mounted) return;
    setState(() => _copiado = true);
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiado = false);
    });
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: FilledButton.tonalIcon(
      onPressed: _copiar,
      icon: AnimatedSwitcher(
        duration: AppMotion.fast,
        child: Icon(
          _copiado ? Icons.check : Icons.copy,
          key: ValueKey(_copiado),
          size: 18,
        ),
      ),
      label: Text(_copiado ? 'Copiado' : widget.rotulo),
    ),
  );
}
