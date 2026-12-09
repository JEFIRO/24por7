import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/formatters/app_formatters.dart';
import '../../core/formatters/error_message.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_brand.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/branding_config.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/app_feedback.dart';
import '../../core/widgets/async_state.dart';
import '../../core/widgets/status_badge.dart';
import '../model/api_client.dart';
import '../model/link_entrada.dart';
import '../model/operational_repository.dart';
import 'link_entrada_cartaz.dart';

/// Gera o PDF do cartaz; trocável nos testes.
typedef GerarCartaz =
    Future<Uint8List> Function({required LinkEntrada link, String? nomeLoja});

/// Link fixo de entrada do Condomínio no App Cliente: o QR que vai na parede
/// e o link que o gestor manda no grupo do condomínio.
class LinkEntradaPage extends StatefulWidget {
  const LinkEntradaPage({
    super.key,
    this.repository,
    this.condominioId,
    this.gerarCartaz = gerarCartazLinkEntrada,
  });

  final LinkEntradaRepository? repository;

  /// Condomínio a abrir direto (botão "QR de entrada" do Condomínio).
  final String? condominioId;
  final GerarCartaz gerarCartaz;

  @override
  State<LinkEntradaPage> createState() => _LinkEntradaPageState();
}

class _LinkEntradaPageState extends State<LinkEntradaPage> {
  late final LinkEntradaRepository _repository =
      widget.repository ?? LinkEntradaRepository();

  List<CondominioAdmin> _condominios = const [];
  bool _carregandoCondominios = true;
  String? _erroCondominios;

  String? _selecionadoId;
  LinkEntrada? _link;
  bool _carregandoLink = false;
  String? _erroLink;

  /// Condomínio sumiu ou foi desativado: volta para o seletor com aviso.
  String? _avisoSeletor;

  bool _regenerando = false;
  bool _imprimindo = false;

  @override
  void initState() {
    super.initState();
    _carregarCondominios();
  }

  Future<void> _carregarCondominios({bool escolher = true}) async {
    setState(() {
      _carregandoCondominios = true;
      _erroCondominios = null;
    });
    try {
      final lista = await _repository.condominiosAtivos();
      String? escolhido;
      if (escolher && lista.isNotEmpty) {
        final ultimo = widget.condominioId ?? await LinkEntradaSelecao.ler();
        escolhido = lista.any((c) => c.id == ultimo) ? ultimo : lista.first.id;
      }
      if (!mounted) return;
      setState(() {
        _condominios = lista;
        _carregandoCondominios = false;
      });
      if (escolhido != null) await _selecionar(escolhido);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _erroCondominios = _mensagem(error);
        _carregandoCondominios = false;
      });
    }
  }

  Future<void> _selecionar(String condominioId) async {
    setState(() {
      _selecionadoId = condominioId;
      _avisoSeletor = null;
    });
    LinkEntradaSelecao.salvar(condominioId);
    await _carregarLink();
  }

  Future<void> _carregarLink() async {
    final id = _selecionadoId;
    if (id == null) return;
    setState(() {
      _carregandoLink = true;
      _erroLink = null;
    });
    try {
      final link = await _repository.carregar(id);
      if (!mounted || _selecionadoId != id) return;
      setState(() => _link = link);
    } catch (error) {
      if (!mounted || _selecionadoId != id) return;
      if (error is ApiException && error.code == 'CONDOMINIUM_NOT_FOUND') {
        await _condominioSumiu();
        return;
      }
      setState(() {
        _link = null;
        _erroLink = _mensagem(error);
      });
    } finally {
      if (mounted && _selecionadoId == id) {
        setState(() => _carregandoLink = false);
      }
    }
  }

  Future<void> _condominioSumiu() async {
    setState(() {
      _selecionadoId = null;
      _link = null;
      _carregandoLink = false;
    });
    await _carregarCondominios(escolher: false);
    if (mounted) {
      setState(
        () => _avisoSeletor = 'Condomínio não encontrado ou desativado.',
      );
    }
  }

  Future<void> _regenerar() async {
    final link = _link;
    if (link == null) return;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: const Text('Gerar um novo link?'),
          content: const Text(
            'O QR impresso e o link que você já mandou vão parar de funcionar. '
            'Quem já entrou continua no condomínio.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('link-entrada-confirmar-regenerar'),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Gerar novo'),
            ),
          ],
        );
      },
    );
    if (confirmado != true || !mounted) return;
    setState(() => _regenerando = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final novo = await _repository.regenerar(link.condominioId);
      if (!mounted) return;
      setState(() => _link = novo);
      _avisar(messenger, 'Novo link gerado. Imprima o cartaz de novo.');
    } catch (error) {
      if (error is ApiException && error.code == 'CONDOMINIUM_NOT_FOUND') {
        if (mounted) await _condominioSumiu();
        return;
      }
      _avisar(messenger, _mensagem(error));
    } finally {
      if (mounted) setState(() => _regenerando = false);
    }
  }

  Future<void> _copiar(String texto) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: texto));
    _avisar(messenger, 'Copiado');
  }

  Future<void> _compartilhar(BuildContext origem, LinkEntrada link) async {
    final texto = link.mensagemCompartilhar;
    // Na web de computador não há folha de compartilhamento: abre o WhatsApp
    // Web com a mensagem pronta.
    if (kIsWeb && !AppBreakpoints.isMobile(context)) {
      final messenger = ScaffoldMessenger.of(context);
      final aberto = await launchUrl(
        Uri.https('wa.me', '/', {'text': texto}),
        webOnlyWindowName: '_blank',
      );
      if (!aberto) {
        await Clipboard.setData(ClipboardData(text: texto));
        _avisar(
          messenger,
          'Não foi possível abrir o WhatsApp. A mensagem foi copiada.',
        );
      }
      return;
    }
    final box = origem.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        subject: 'App 24/7 no ${link.condominioNome}',
        text: texto,
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  Future<void> _imprimir(BuildContext origem, LinkEntrada link) async {
    final messenger = ScaffoldMessenger.of(context);
    final nome = BrandingScope.of(context).displayName;
    final box = origem.findRenderObject() as RenderBox?;
    setState(() => _imprimindo = true);
    try {
      final bytes = await widget.gerarCartaz(
        link: link,
        // Sem nome da Empresa configurado, o cartaz não leva o nome do painel.
        nomeLoja: nome == AppBrand.name ? null : nome,
      );
      final arquivo = 'cartaz-${_slug(link.condominioNome)}.pdf';
      if (kIsWeb) {
        await Printing.layoutPdf(name: arquivo, onLayout: (_) async => bytes);
      } else {
        await Printing.sharePdf(
          bytes: bytes,
          filename: arquivo,
          bounds: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        );
      }
    } catch (error) {
      _avisar(messenger, 'Não foi possível gerar o cartaz. Tente de novo.');
    } finally {
      if (mounted) setState(() => _imprimindo = false);
    }
  }

  static String _slug(String texto) {
    final base = texto
        .toLowerCase()
        .replaceAll(RegExp('[áàâã]'), 'a')
        .replaceAll(RegExp('[éê]'), 'e')
        .replaceAll('í', 'i')
        .replaceAll(RegExp('[óôõ]'), 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return base.isEmpty ? 'condominio' : base;
  }

  void _avisar(ScaffoldMessengerState messenger, String texto) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  static String _mensagem(Object error) {
    if (error is ApiException) {
      if (error.statusCode == 403) return 'Sem permissão.';
      if (error.isConnectionProblem) {
        return 'Não foi possível conectar. Tente novamente.';
      }
      return error.friendlyMessage;
    }
    return errorMessage(error);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        AppContent(
          maxWidth: AppLayout.formMaxWidth + 200,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppPageHeader(
                title: 'Link de entrada',
                subtitle:
                    'O QR e o link que levam os moradores para o '
                    'condomínio no App 24/7.',
              ),
              const SizedBox(height: AppSpacing.xl),
              ..._corpo(context),
              const SizedBox(height: AppSpacing.section),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _corpo(BuildContext context) {
    if (_carregandoCondominios && _condominios.isEmpty) {
      return const [
        AppLoadingState(
          label: 'Carregando condomínios…',
          layout: AppSkeletonLayout.detail,
          inline: true,
        ),
      ];
    }
    if (_erroCondominios != null && _condominios.isEmpty) {
      return [
        AppErrorState(
          title: 'Não foi possível carregar os condomínios',
          message: _erroCondominios!,
          onRetry: _carregarCondominios,
        ),
      ];
    }
    if (_condominios.isEmpty) {
      return [
        if (_avisoSeletor != null) ...[
          AppBanner(tone: AppStatusTone.critical, message: _avisoSeletor!),
          const SizedBox(height: AppSpacing.lg),
        ],
        AppEmptyState(
          icon: Icons.apartment_outlined,
          title: 'Nenhum condomínio ativo',
          message:
              'Cadastre um condomínio para gerar o link de entrada dos '
              'moradores.',
          action: FilledButton.icon(
            onPressed: () =>
                Navigator.pushReplacementNamed(context, AppRoutes.condominios),
            icon: const Icon(Icons.add),
            label: const Text('Ir para Condomínios'),
          ),
        ),
      ];
    }
    final mostrarSeletor = _condominios.length > 1 || _selecionadoId == null;
    return [
      if (_avisoSeletor != null) ...[
        AppBanner(tone: AppStatusTone.critical, message: _avisoSeletor!),
        const SizedBox(height: AppSpacing.lg),
      ],
      if (mostrarSeletor) ...[
        _seletor(context),
        const SizedBox(height: AppSpacing.xl),
      ],
      AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.base,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: KeyedSubtree(
          key: ValueKey('${_selecionadoId}_${_link?.codigo}_$_erroLink'),
          child: _conteudoLink(context),
        ),
      ),
    ];
  }

  Widget _seletor(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 380),
    child: DropdownButtonFormField<String>(
      key: const Key('link-entrada-condominio'),
      initialValue: _selecionadoId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Condomínio',
        prefixIcon: Icon(Icons.apartment_outlined),
      ),
      hint: const Text('Escolha o condomínio'),
      items: [
        for (final item in _condominios)
          DropdownMenuItem(
            value: item.id,
            child: Text(item.nome, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: _regenerando
          ? null
          : (id) {
              if (id != null && id != _selecionadoId) _selecionar(id);
            },
    ),
  );

  Widget _conteudoLink(BuildContext context) {
    if (_selecionadoId == null) return const SizedBox.shrink();
    final link = _link;
    if (link == null && _carregandoLink) {
      return const AppLoadingState(
        label: 'Carregando link de entrada…',
        layout: AppSkeletonLayout.detail,
        inline: true,
      );
    }
    if (link == null) {
      return AppErrorState(
        title: 'Não foi possível carregar o link',
        message: _erroLink ?? 'Tente novamente.',
        onRetry: _carregarLink,
      );
    }
    return _LinkEntradaView(
      link: link,
      ocupado: _regenerando || _carregandoLink,
      regenerando: _regenerando,
      imprimindo: _imprimindo,
      onCopiarCodigo: () => _copiar(link.codigoFormatado),
      onCopiarLink: () => _copiar(link.url!),
      onCompartilhar: (origem) => _compartilhar(origem, link),
      onImprimir: (origem) => _imprimir(origem, link),
      onRegenerar: _regenerar,
    );
  }
}

class _LinkEntradaView extends StatelessWidget {
  const _LinkEntradaView({
    required this.link,
    required this.ocupado,
    required this.regenerando,
    required this.imprimindo,
    required this.onCopiarCodigo,
    required this.onCopiarLink,
    required this.onCompartilhar,
    required this.onImprimir,
    required this.onRegenerar,
  });

  final LinkEntrada link;
  final bool ocupado;
  final bool regenerando;
  final bool imprimindo;
  final VoidCallback onCopiarCodigo;
  final VoidCallback onCopiarLink;
  final ValueChanged<BuildContext> onCompartilhar;
  final ValueChanged<BuildContext> onImprimir;
  final VoidCallback onRegenerar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mobile = AppBreakpoints.isMobile(context);
    final temUrl = link.url != null;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    final detalhes = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(link.condominioNome, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(
          temUrl
              ? 'Os moradores leem este QR ou abrem o link para entrar no '
                    'condomínio pelo App 24/7.'
              : 'Os moradores digitam este código no App 24/7 para entrar no '
                    'condomínio.',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text('Código', style: muted),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Flexible(
              // O código nunca quebra no hífen: em tela estreita, encolhe.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  link.codigoFormatado,
                  key: const Key('link-entrada-codigo'),
                  maxLines: 1,
                  softWrap: false,
                  style:
                      (mobile
                              ? theme.textTheme.headlineSmall
                              : theme.textTheme.headlineMedium)
                          ?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                            letterSpacing: 1.5,
                            fontWeight:
                                theme.textTheme.headlineMedium?.fontWeight,
                          ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            TextButton.icon(
              key: const Key('link-entrada-copiar-codigo'),
              onPressed: onCopiarCodigo,
              icon: const Icon(Icons.content_copy_outlined, size: 18),
              label: const Text('Copiar'),
            ),
          ],
        ),
        if (temUrl) ...[
          const SizedBox(height: AppSpacing.lg),
          Text('Link', style: muted),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: link.url!,
                  child: Text(
                    link.urlCurta!,
                    key: const Key('link-entrada-url'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              TextButton.icon(
                key: const Key('link-entrada-copiar-link'),
                onPressed: onCopiarLink,
                icon: const Icon(Icons.link, size: 18),
                label: const Text('Copiar link'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _acoes(context, mobile),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!temUrl) ...[
          const AppBanner(
            key: Key('link-entrada-sem-url'),
            tone: AppStatusTone.warning,
            message:
                'O endereço do link não está configurado no servidor. Por '
                'enquanto, passe o código aos clientes.',
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
        if (temUrl && mobile) ...[
          Center(child: _QrEntrada(url: link.url!, tamanho: 220)),
          const SizedBox(height: AppSpacing.xl),
          detalhes,
        ] else if (temUrl)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _QrEntrada(url: link.url!, tamanho: 232),
              const SizedBox(width: AppSpacing.xxl),
              Expanded(child: detalhes),
            ],
          )
        else
          detalhes,
        const SizedBox(height: AppSpacing.xxl),
        Divider(height: 1, color: scheme.outlineVariant),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            Text(
              link.geradoEm == null
                  ? 'Link ativo'
                  : 'Gerado em ${AppFormatters.dateTime(link.geradoEm)}',
              style: muted?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            TextButton.icon(
              key: const Key('link-entrada-regenerar'),
              onPressed: ocupado ? null : onRegenerar,
              icon: AppBusyIcon(busy: regenerando, icon: Icons.autorenew),
              label: Text(regenerando ? 'Gerando…' : 'Gerar novo link'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _acoes(BuildContext context, bool mobile) {
    final compartilhar = Builder(
      builder: (origem) => FilledButton.icon(
        key: const Key('link-entrada-compartilhar'),
        onPressed: ocupado ? null : () => onCompartilhar(origem),
        icon: const Icon(Icons.share_outlined),
        label: const Text('Compartilhar no WhatsApp'),
      ),
    );
    final imprimir = Builder(
      builder: (origem) => OutlinedButton.icon(
        key: const Key('link-entrada-imprimir'),
        onPressed: ocupado || imprimindo ? null : () => onImprimir(origem),
        icon: AppBusyIcon(busy: imprimindo, icon: Icons.print_outlined),
        label: Text(imprimindo ? 'Gerando cartaz…' : 'Imprimir cartaz'),
      ),
    );
    if (mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          compartilhar,
          const SizedBox(height: AppSpacing.sm),
          imprimir,
        ],
      );
    }
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [compartilhar, imprimir],
    );
  }
}

/// QR sempre preto no branco, inclusive no tema escuro, com margem branca de
/// sobra (o padrão pede pelo menos 4 módulos).
class _QrEntrada extends StatelessWidget {
  const _QrEntrada({required this.url, required this.tamanho});
  final String url;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'QR Code do link de entrada',
    child: Container(
      key: const Key('link-entrada-qr'),
      padding: const EdgeInsets.all(AppSpacing.xxl),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: QrImageView(
        data: url,
        size: tamanho,
        padding: EdgeInsets.zero,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        backgroundColor: Colors.white,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Colors.black,
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Colors.black,
        ),
      ),
    ),
  );
}
