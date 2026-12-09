import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/formatters/app_formatters.dart';
import '../../core/formatters/app_validators.dart';
import '../../core/formatters/decimal_input_formatter.dart';
import '../../core/formatters/mask_input_formatter.dart';
import '../../core/formatters/quantity_input_formatter.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/status_badge.dart';
import '../model/categoria_produto.dart';
import '../model/nota_fiscal_entrada.dart';
import '../model/nota_fiscal_entrada_repository.dart';
import '../model/produto.dart';
import '../model/produto_repository.dart';
import 'scanner_page.dart';

/// Entrada de mercadoria pela NF-e do fornecedor: chave do DANFE ou XML, revisão
/// item a item e, ao confirmar, produtos novos no catálogo e ENTRADA no estoque central.
class NotaFiscalEntradaPage extends StatefulWidget {
  const NotaFiscalEntradaPage({super.key, this.repository, this.produtos});
  final NotaFiscalEntradaRepository? repository;
  final Future<List<Produto>> Function()? produtos;

  @override
  State<NotaFiscalEntradaPage> createState() => _NotaFiscalEntradaPageState();
}

class _NotaFiscalEntradaPageState extends State<NotaFiscalEntradaPage> {
  late final NotaFiscalEntradaRepository _repository;
  final _chave = TextEditingController();
  final _chaveForm = GlobalKey<FormState>();
  ChaveAcessoNfe? _consulta;
  NotaFiscalEntrada? _nota;
  List<Produto>? _catalogo;
  List<CategoriaProduto>? _categorias;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? NotaFiscalEntradaRepository();
  }

  @override
  void dispose() {
    _chave.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _digitos => _chave.text.replaceAll(RegExp(r'\D'), '');

  Future<void> _escanear() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const ScannerPage(
          title: 'Chave da NF-e',
          hint: 'Aponte para o código de barras do DANFE',
        ),
      ),
    );
    if (code == null || !mounted) return;
    _chave.text = MaskInputFormatter.chaveNfe.apply(code);
    await _consultar();
  }

  Future<void> _consultar() async {
    if (!_chaveForm.currentState!.validate()) return;
    await _run(() async {
      final consulta = await _repository.consultarChave(_digitos);
      if (mounted) setState(() => _consulta = consulta);
    });
  }

  Future<void> _abrir(String id) =>
      _run(() async => _mostrar(await _repository.buscar(id)));

  Future<void> _buscarNaSefaz() =>
      _run(() async => _mostrar(await _repository.importarPorChave(_digitos)));

  Future<void> _enviarXml() async {
    PlatformFile? file;
    try {
      file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['xml'],
      );
    } catch (error) {
      setState(() => _error = errorMessage(error));
      return;
    }
    if (file == null || !mounted) return;
    final selected = file;
    await _run(
      () async => _mostrar(
        await _repository.enviarXml(
          await selected.readAsBytes(),
          selected.name,
        ),
      ),
    );
  }

  void _mostrar(NotaFiscalEntrada nota) {
    if (!mounted) return;
    setState(() {
      _nota = nota;
      _chave.text = MaskInputFormatter.chaveNfe.apply(nota.chave);
    });
  }

  Future<void> _confirmar() async {
    final nota = _nota;
    if (nota == null || !nota.podeConfirmar) return;
    await _run(() async => _mostrar(await _repository.confirmar(nota.id)));
  }

  void _novaNota() => setState(() {
    _nota = null;
    _consulta = null;
    _error = null;
    _chave.clear();
  });

  Future<void> _editar(NotaFiscalItem item) async {
    final nota = _nota;
    if (nota == null || nota.concluida) return;
    // Sem o catálogo não dá para vincular: avisa e deixa tentar de novo em
    // vez de abrir o editor com a lista vazia.
    if (_catalogo == null) {
      try {
        _catalogo =
            await (widget.produtos ?? ProdutoRepository().listarTodos)();
      } catch (_) {
        if (mounted) {
          setState(
            () => _error =
                'Não foi possível carregar o catálogo de produtos. '
                'Confira a conexão e toque no item de novo.',
          );
        }
        return;
      }
    }
    // Categorias só servem para criar produto; uma falha aqui não bloqueia o
    // vínculo e é tentada de novo no próximo item.
    List<CategoriaProduto> categorias;
    try {
      categorias = _categorias ??= (await CategoriaProdutoRepository(
        client: _repository.client,
      ).listar()).ativas;
    } catch (_) {
      categorias = const [];
    }
    if (!mounted) return;
    setState(() => _error = null);
    final ajuste = await showModalBottomSheet<_Ajuste>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ItemEditor(
        item: item,
        catalogo: _catalogo!,
        categorias: categorias,
        naoReduzirPreco: nota.naoReduzirPreco,
      ),
    );
    if (ajuste == null) return;
    await _run(
      () async => _mostrar(
        await _repository.ajustarItem(
          nota.id,
          item.id,
          acao: ajuste.acao,
          produtoId: ajuste.produtoId,
          nomeProduto: ajuste.nomeProduto,
          precoVenda: ajuste.precoVenda,
          categoria: ajuste.categoria,
          fatorConversao: ajuste.fatorConversao,
          usarMargem: ajuste.usarMargem,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nota = _nota;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Importar NF-e'),
        actions: [
          if (nota != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: TextButton(
                onPressed: _loading ? null : _novaNota,
                child: const Text('Ler outra NF-e'),
              ),
            ),
        ],
      ),
      body: ListView(
        children: [
          AppContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loading) ...[
                  const LinearProgressIndicator(minHeight: 2),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (_error != null) ...[
                  AppBanner(tone: AppStatusTone.critical, message: _error!),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (nota == null)
                  _entrada(context)
                else
                  _revisao(context, nota),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _entrada(BuildContext context) {
    final theme = Theme.of(context);
    final consulta = _consulta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionTitle(
          'Chave de acesso',
          subtitle:
              'Os 44 dígitos impressos no DANFE, abaixo do código de barras',
        ),
        Form(
          key: _chaveForm,
          child: TextFormField(
            controller: _chave,
            keyboardType: TextInputType.number,
            inputFormatters: const [MaskInputFormatter.chaveNfe],
            validator: AppValidators.chaveNfe,
            style: tabularFigures,
            decoration: InputDecoration(
              labelText: 'Chave da NF-e',
              hintText:
                  '0000 0000 0000 0000 0000 0000 0000 0000 0000 0000 0000',
              suffixIcon: IconButton(
                tooltip: 'Ler código de barras do DANFE',
                onPressed: _loading ? null : _escanear,
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ),
            onFieldSubmitted: (_) => _consultar(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: _loading ? null : _consultar,
            icon: const Icon(Icons.search, size: 18),
            label: const Text('Consultar chave'),
          ),
        ),
        if (consulta != null) ...[
          const SizedBox(height: AppSpacing.lg),
          AppListRow(
            leading: const AppIconWell(Icons.receipt_long_outlined),
            title: 'NF-e nº ${consulta.numero} · série ${consulta.serie}',
            meta:
                'Emitente ${_cnpj(consulta.emitenteCnpj)}\n${consulta.mensagem}',
            metaMaxLines: 3,
            showDivider: false,
            trailing: consulta.notaId != null
                ? FilledButton(
                    onPressed: _loading ? null : () => _abrir(consulta.notaId!),
                    child: const Text('Abrir'),
                  )
                : consulta.sefazDisponivel
                ? FilledButton(
                    onPressed: _loading ? null : _buscarNaSefaz,
                    child: const Text('Buscar na SEFAZ'),
                  )
                : null,
          ),
        ],
        const SizedBox(height: AppSpacing.xxl),
        const AppSectionTitle(
          'XML da NF-e',
          subtitle:
              'O arquivo .xml que o fornecedor envia por e-mail junto com o DANFE',
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: _loading ? null : _enviarXml,
            icon: const Icon(Icons.upload_file, size: 18),
            label: const Text('Enviar XML'),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Nada é gravado no estoque antes da sua confirmação. A busca automática '
          'pela chave na SEFAZ exige o certificado digital A1 da Empresa.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _revisao(BuildContext context, NotaFiscalEntrada nota) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionTitle(
          nota.emitenteNome,
          subtitle: [
            'NF-e nº ${nota.numero} · série ${nota.serie}',
            _cnpj(nota.emitenteCnpj),
            if (nota.dataEmissao != null)
              'Emitida em ${AppFormatters.dateTime(nota.dataEmissao)}',
          ].join(' · '),
          trailing: Text(
            AppFormatters.currencyText('${nota.valorTotal}'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            AppStatusBadge(label: '${nota.itens.length} itens'),
            if (nota.totalPendentes > 0)
              AppStatusBadge(
                label: '${nota.totalPendentes} pendentes',
                tone: AppStatusTone.critical,
              ),
            if (nota.totalAvisos > 0)
              AppStatusBadge(
                label: '${nota.totalAvisos} para conferir',
                tone: AppStatusTone.warning,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (nota.concluida)
          AppBanner(
            tone: AppStatusTone.success,
            message:
                'Entrada lançada no estoque central: ${nota.entradasLancadas} itens, '
                '${nota.produtosCriados} produtos novos no catálogo.',
          )
        else
          AppBanner(
            tone: AppStatusTone.info,
            message:
                'Toque em um item para ajustar. Produtos novos precisam de preço de venda; '
                'itens em caixa ou fardo pedem quantas unidades vêm em cada embalagem.',
          ),
        const SizedBox(height: AppSpacing.md),
        for (final item in nota.itens)
          AppListRow(
            key: ValueKey('nfe-item-${item.numeroItem}'),
            title: item.descricao,
            meta: _metaItem(item),
            metaMaxLines: 3,
            trailing: _badge(item.status),
            onTap: nota.concluida || _loading ? null : () => _editar(item),
          ),
        if (!nota.concluida) ...[
          const SizedBox(height: AppSpacing.lg),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _loading || !nota.podeConfirmar ? null : _confirmar,
              icon: const Icon(Icons.inventory_2_outlined, size: 18),
              label: Text('Confirmar entrada (${nota.itens.length} itens)'),
            ),
          ),
        ],
      ],
    );
  }

  String _metaItem(NotaFiscalItem item) {
    final quantidade = item.fatorConversao == 1
        ? '${_qtd(item.quantidade)} ${item.unidadeComercial}'
        : '${_qtd(item.quantidade)} ${item.unidadeComercial} × ${_qtd(item.fatorConversao)} '
              '= ${_qtd(item.quantidadeEntrada)} ${item.unidadeMedida}';
    final preco = item.precoVenda;
    final margem = item.precoAutomatico && item.margemPercentual != null
        ? ' (margem ${_qtd(item.margemPercentual!)}%)'
        : '';
    final String destino;
    if (item.criar) {
      destino =
          'Novo: ${item.nomeProduto ?? item.descricao}'
          '${preco == null ? '' : ' a ${_reais(preco)}$margem'}';
    } else {
      final atual = item.precoAtual;
      final mudaPreco = preco != null && atual != null && preco != atual;
      destino =
          '→ ${item.produtoNome ?? 'escolha o produto'}'
          '${mudaPreco ? ' · preço ${_reais(atual)} → ${_reais(preco)}$margem' : ''}';
    }
    final lotes = _resumoLotes(item.lotes);
    return [
      '$quantidade · ${AppFormatters.currencyText('${item.valorTotal}')}',
      destino,
      ?lotes,
      if (item.mensagem != null && item.status != 'PRONTO') item.mensagem!,
    ].join('\n');
  }

  Widget _badge(String status) => switch (status) {
    'PENDENTE' => const AppStatusBadge(
      label: 'Pendente',
      tone: AppStatusTone.critical,
    ),
    'AVISO' => const AppStatusBadge(
      label: 'Conferir',
      tone: AppStatusTone.warning,
    ),
    'IMPORTADO' => const AppStatusBadge(
      label: 'Lançado',
      tone: AppStatusTone.success,
    ),
    _ => const AppStatusBadge(label: 'Pronto', tone: AppStatusTone.success),
  };
}

class _Ajuste {
  const _Ajuste({
    required this.acao,
    required this.fatorConversao,
    this.produtoId,
    this.nomeProduto,
    this.precoVenda,
    this.categoria,
    this.usarMargem = false,
  });
  final String acao;
  final num fatorConversao;
  final String? produtoId;
  final String? nomeProduto;
  final num? precoVenda;
  final String? categoria;

  /// Recalcular o preço pela margem da categoria no servidor.
  final bool usarMargem;
}

class _ItemEditor extends StatefulWidget {
  const _ItemEditor({
    required this.item,
    required this.catalogo,
    required this.categorias,
    this.naoReduzirPreco = true,
  });
  final NotaFiscalItem item;
  final List<Produto> catalogo;
  final List<CategoriaProduto> categorias;
  final bool naoReduzirPreco;

  @override
  State<_ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<_ItemEditor> {
  late String _acao = widget.item.acao;
  late String? _produtoId = widget.item.produtoId;
  late String? _categoriaId = widget.item.criar
      ? widget.item.categoriaId
      : null;
  final _form = GlobalKey<FormState>();
  late final _nome = TextEditingController(
    text: widget.item.nomeProduto ?? widget.item.descricao,
  );
  late final _preco = TextEditingController(
    text: _texto(_precoPelaMargem ? _previsto : widget.item.precoVenda),
  );
  late final _fator = TextEditingController(
    text: _qtd(widget.item.fatorConversao),
  );

  /// O preço segue a margem enquanto não for digitado à mão.
  late bool _precoPelaMargem =
      widget.item.precoAutomatico || widget.item.precoVenda == null;
  String? _erro;

  static final _precoFormatter = DecimalInputFormatter(decimalDigits: 2);

  /// Mesmo formato que a máscara produz ("1.234,56").
  static String _texto(num? valor) =>
      valor == null ? '' : _precoFormatter.format((valor * 100).round());

  @override
  void dispose() {
    _nome.dispose();
    _preco.dispose();
    _fator.dispose();
    super.dispose();
  }

  num? _decimal(String text) {
    final value = text.trim();
    // "1.234,56" ou "5,50" no formato brasileiro; "5.50" também é aceito.
    return num.tryParse(
      value.contains(',')
          ? value.replaceAll('.', '').replaceAll(',', '.')
          : value,
    );
  }

  Produto? get _produto =>
      widget.catalogo.where((p) => p.id == _produtoId).firstOrNull;

  num? _margemDa(String? categoriaId) => widget.categorias
      .where((c) => c.id == categoriaId)
      .firstOrNull
      ?.margemPercentual;

  /// Margem que vale para o item: a da categoria escolhida (produto novo)
  /// ou a da categoria do produto do catálogo.
  num? get _margem {
    if (_acao == 'CRIAR') return _margemDa(_categoriaId);
    if (_produtoId == widget.item.produtoId &&
        widget.item.margemPercentual != null) {
      return widget.item.margemPercentual;
    }
    return _margemDa(_produto?.categoriaId);
  }

  /// Preço de hoje do produto do catálogo escolhido.
  num? get _atual {
    if (_acao != 'VINCULAR' || _produtoId == null) return null;
    if (_produtoId == widget.item.produtoId && widget.item.precoAtual != null) {
      return widget.item.precoAtual;
    }
    final preco = _produto?.preco.normalized;
    return preco == null ? null : num.tryParse(preco);
  }

  num get _fatorAtual => _decimal(_fator.text) ?? widget.item.fatorConversao;

  /// Caixa ou fardo ainda com 1 unidade por embalagem: o custo é o da
  /// embalagem inteira e a margem espera o fator.
  bool get _aguardandoFator =>
      widget.item.embalagem &&
      _fatorAtual == 1 &&
      !widget.item.fatorConfirmado &&
      !_fatorDigitado;

  /// O usuário mexeu nas unidades por embalagem neste editor.
  bool _fatorDigitado = false;

  num get _custo {
    final entrada = widget.item.quantidade * _fatorAtual;
    return entrada == 0 ? 0 : widget.item.valorTotal / entrada;
  }

  /// Prévia do cálculo do servidor: custo + margem, para cima nos 10 centavos.
  num? get _sugerido {
    final m = _margem;
    if (m == null || _custo <= 0 || _aguardandoFator) return null;
    final centavos = (_custo * (100 + m) - 1e-6).ceil();
    return (centavos / 10).ceil() / 10;
  }

  /// Sugestão menor que o preço atual e a regra "não baixar" ligada.
  bool get _mantemAtual {
    final s = _sugerido;
    final a = _atual;
    return s != null && a != null && widget.naoReduzirPreco && s < a;
  }

  /// O que o servidor vai gravar com "usar margem" (prévia do campo).
  num? get _previsto {
    if (_sugerido == null || _mantemAtual) return _atual;
    return _sugerido;
  }

  void _usarMargem() {
    setState(() {
      _precoPelaMargem = true;
      _preco.text = _texto(_previsto);
    });
  }

  /// Muda produto, categoria, ação ou fator: o preço automático acompanha.
  void _recalcular(VoidCallback mudanca) {
    setState(() {
      mudanca();
      if (_precoPelaMargem) _preco.text = _texto(_previsto);
    });
  }

  void _salvar() {
    setState(() => _erro = null);
    if (!_form.currentState!.validate()) return;
    final fator = _decimal(_fator.text)!;
    final preco = _decimal(_preco.text);
    if (_acao == 'VINCULAR') {
      if (_produtoId == null) {
        setState(() => _erro = 'Escolha o produto do catálogo');
        return;
      }
      Navigator.pop(
        context,
        _Ajuste(
          acao: _acao,
          produtoId: _produtoId,
          fatorConversao: fator,
          precoVenda: _precoPelaMargem ? null : preco,
          usarMargem: _precoPelaMargem,
        ),
      );
      return;
    }
    if (_categoriaId == null) {
      setState(() => _erro = 'Escolha a categoria');
      return;
    }
    if (_precoPelaMargem && _aguardandoFator) {
      setState(
        () => _erro =
            'Informe quantas unidades vêm em cada '
            '${widget.item.unidadeComercial} ou digite o preço de venda',
      );
      return;
    }
    if (_precoPelaMargem && _margem == null) {
      setState(
        () => _erro = 'Esta categoria não tem margem: informe o preço de venda',
      );
      return;
    }
    Navigator.pop(
      context,
      _Ajuste(
        acao: _acao,
        nomeProduto: _nome.text.trim(),
        precoVenda: _precoPelaMargem ? null : preco,
        categoria: _categoriaId,
        fatorConversao: fator,
        usarMargem: _precoPelaMargem,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final theme = Theme.of(context);
    final entrada = item.quantidade * _fatorAtual;
    final sugerido = _sugerido;
    final margem = _margem;
    final atual = _atual;
    final ajuda = _aguardandoFator
        ? [
            'Custo: ${_reais(_custo)} por ${item.unidadeComercial}',
            if (margem != null)
              'informe as unidades por ${item.unidadeComercial} para '
                  'calcular pela margem',
            if (atual != null) 'preço atual ${_reais(atual)}',
          ].join(' · ')
        : [
            'Custo: ${_reais(_custo)} por ${item.unidadeMedida}',
            if (margem != null && sugerido != null)
              'margem ${_qtd(margem)}% → ${_reais(sugerido)}',
            if (atual != null)
              _mantemAtual
                  ? 'mantém o preço atual ${_reais(atual)} (não baixar)'
                  : 'preço atual ${_reais(atual)}',
          ].join(' · ');
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(item.descricao, style: theme.textTheme.titleMedium),
              Text(
                [
                  if (item.ean != null)
                    'EAN ${item.ean}'
                  else
                    'Sem código de barras',
                  if (item.ncm != null) 'NCM ${item.ncm}',
                ].join(' · '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (item.lotes.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                for (final lote in item.lotes)
                  Text(
                    [
                      'Lote ${lote.numeroLote}',
                      if (lote.quantidade != null)
                        lote.quantidadeEntrada != null &&
                                lote.quantidadeEntrada != lote.quantidade
                            ? '${_qtd(lote.quantidade!)} ${item.unidadeComercial}'
                                  ' (${_qtd(lote.quantidadeEntrada!)} ${item.unidadeMedida})'
                            : '${_qtd(lote.quantidade!)} ${item.unidadeComercial}',
                      if (lote.dataFabricacao != null)
                        'fabricação ${_dataBr(lote.dataFabricacao!)}',
                      if (lote.dataValidade != null)
                        'validade ${_dataBr(lote.dataValidade!)}',
                    ].join(' · '),
                    key: ValueKey('nfe-lote-${lote.numeroLote}'),
                    style: theme.textTheme.bodySmall,
                  ),
              ],
              const SizedBox(height: AppSpacing.lg),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'VINCULAR',
                    label: Text('Produto do catálogo'),
                    icon: Icon(Icons.link),
                  ),
                  ButtonSegment(
                    value: 'CRIAR',
                    label: Text('Criar produto'),
                    icon: Icon(Icons.add),
                  ),
                ],
                selected: {_acao},
                onSelectionChanged: (value) => _recalcular(() {
                  _acao = value.first;
                  _precoPelaMargem = true;
                  // Produto novo herda a categoria do produto que estava
                  // vinculado (ou a sugerida pelo NCM).
                  if (_acao == 'CRIAR') {
                    _categoriaId ??=
                        _produto?.categoriaId ?? widget.item.categoriaId;
                  }
                }),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_acao == 'VINCULAR')
                DropdownMenu<String>(
                  initialSelection: _produtoId,
                  expandedInsets: EdgeInsets.zero,
                  enableFilter: true,
                  requestFocusOnTap: true,
                  label: const Text('Produto'),
                  onSelected: (value) => _recalcular(() {
                    _produtoId = value;
                    _precoPelaMargem = true;
                  }),
                  dropdownMenuEntries: [
                    for (final produto in widget.catalogo)
                      if (produto.id != null)
                        DropdownMenuEntry(
                          value: produto.id!,
                          label: produto.nome,
                        ),
                  ],
                )
              else ...[
                TextFormField(
                  controller: _nome,
                  textCapitalization: TextCapitalization.sentences,
                  validator: AppValidators.obrigatorio(
                    'Informe o nome do produto',
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Nome do produto',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownMenu<String>(
                  key: const Key('nfe-item-categoria'),
                  initialSelection: _categoriaId,
                  expandedInsets: EdgeInsets.zero,
                  label: const Text('Categoria'),
                  onSelected: (value) =>
                      _recalcular(() => _categoriaId = value),
                  dropdownMenuEntries: [
                    for (final c in widget.categorias)
                      DropdownMenuEntry(
                        value: c.id,
                        label: c.margemTexto == null
                            ? c.nome
                            : '${c.nome} (+${c.margemTexto})',
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                key: const Key('nfe-item-preco'),
                controller: _preco,
                keyboardType: TextInputType.number,
                inputFormatters: [_precoFormatter],
                style: tabularFigures,
                // Pela margem o servidor calcula; digitado, precisa ser > 0.
                validator: (value) => _precoPelaMargem
                    ? null
                    : AppValidators.valorPositivo(
                        value,
                        vazio: 'Informe o preço de venda',
                      ),
                onChanged: (_) => setState(() => _precoPelaMargem = false),
                decoration: InputDecoration(
                  labelText: _acao == 'VINCULAR'
                      ? 'Novo preço de venda'
                      : 'Preço de venda',
                  prefixText: 'R\$ ',
                  helperText: ajuda,
                  helperMaxLines: 2,
                  suffixIcon: margem != null && !_precoPelaMargem
                      ? TextButton(
                          onPressed: _usarMargem,
                          child: const Text('Usar margem'),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _fator,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [QuantityInputFormatter()],
                style: tabularFigures,
                validator: (value) => AppValidators.quantidade(
                  value,
                  vazio: 'Informe quantas unidades vêm em cada embalagem',
                  naoPositiva: 'Precisa ser maior que zero',
                ),
                onChanged: (_) => _recalcular(() => _fatorDigitado = true),
                decoration: InputDecoration(
                  labelText: 'Unidades por ${item.unidadeComercial}',
                  helperText:
                      '${_qtd(item.quantidade)} ${item.unidadeComercial} na nota → '
                      'entram ${_qtd(entrada)} ${item.unidadeMedida} no estoque'
                      '${item.fatorLembrado && !_fatorDigitado ? ' · como na última nota deste fornecedor' : ''}',
                  helperMaxLines: 2,
                ),
              ),
              if (_erro != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppBanner(tone: AppStatusTone.critical, message: _erro!),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(onPressed: _salvar, child: const Text('Salvar')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _dataBr(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

/// "Lote L1 · validade 01/04/2027" ou "2 lotes · validade a partir de ...".
String? _resumoLotes(List<LoteNotaFiscal> lotes) {
  if (lotes.isEmpty) return null;
  final validade = lotes.first.dataValidade;
  final quando = validade == null ? '' : ' · validade ${_dataBr(validade)}';
  if (lotes.length == 1) return 'Lote ${lotes.first.numeroLote}$quando';
  return '${lotes.length} lotes'
      '${validade == null ? '' : ' · validade a partir de ${_dataBr(validade)}'}';
}

String _reais(num valor) =>
    AppFormatters.currencyText(valor.toStringAsFixed(2));

String _qtd(num value) {
  final text = value.toStringAsFixed(3);
  return text.replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
}

String _cnpj(String value) {
  final d = value.replaceAll(RegExp(r'\D'), '');
  if (d.length != 14) return value;
  return '${d.substring(0, 2)}.${d.substring(2, 5)}.${d.substring(5, 8)}/'
      '${d.substring(8, 12)}-${d.substring(12)}';
}
