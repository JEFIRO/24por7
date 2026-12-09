import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../model/produto.dart';
import 'scanner_page.dart';

/// Campo de formulário para escolher um produto do catálogo. Em vez de um
/// menu com o catálogo inteiro, abre uma busca por nome, SKU ou código de
/// barras, com leitor pela câmera no celular. Começa vazio de propósito:
/// pré-escolher o primeiro produto levava a lançar no produto errado.
class ProdutoSelectField extends FormField<String> {
  ProdutoSelectField({
    required List<Produto> produtos,
    super.initialValue,
    ValueChanged<String>? onChanged,
    super.validator,
    String label = 'Produto',
    super.key,
  }) : super(
         builder: (field) {
           final selecionado = produtos
               .where((p) => p.id == field.value)
               .firstOrNull;
           final theme = Theme.of(field.context);
           // Para o TalkBack é um botão que abre a busca; o valor e o erro
           // são lidos junto, já que o InputDecorator não é um campo de
           // texto de verdade.
           Future<void> abrir() async {
             final id = await showProdutoSearch(
               context: field.context,
               produtos: produtos,
             );
             if (id == null) return;
             field.didChange(id);
             // Já escolheu: o "Escolha o produto" não pode ficar na tela.
             if (field.hasError) field.validate();
             onChanged?.call(id);
           }

           return Semantics(
             button: true,
             onTap: abrir,
             label: label,
             value: [
               selecionado?.nome ?? 'nenhum produto escolhido',
               if (field.errorText != null) 'Erro: ${field.errorText}',
             ].join('. '),
             hint: 'Abre a busca de produto',
             excludeSemantics: true,
             child: InkWell(
               onTap: abrir,
               child: InputDecorator(
                 isEmpty: selecionado == null,
                 decoration: InputDecoration(
                   labelText: label,
                   hintText: 'Toque para buscar',
                   hintMaxLines: 1,
                   errorText: field.errorText,
                   suffixIcon: const Icon(Icons.search),
                 ),
                 child: selecionado == null
                     ? null
                     : Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         mainAxisSize: MainAxisSize.min,
                         children: [
                           Text(
                             selecionado.nome,
                             maxLines: 2,
                             overflow: TextOverflow.ellipsis,
                             style: theme.textTheme.bodyLarge,
                           ),
                           Text(
                             'SKU ${selecionado.codigoInterno}',
                             style: theme.textTheme.bodySmall?.copyWith(
                               color: theme.colorScheme.onSurfaceVariant,
                             ),
                           ),
                         ],
                       ),
               ),
             ),
           );
         },
       );
}

/// Busca de produto em folha inferior (celular) ou diálogo (tablet e
/// desktop). Devolve o id escolhido.
Future<String?> showProdutoSearch({
  required BuildContext context,
  required List<Produto> produtos,
}) {
  final busca = _ProdutoSearch(produtos: produtos);
  if (AppBreakpoints.isMobile(context)) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .85,
        child: busca,
      ),
    );
  }
  return showDialog<String>(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(width: 560, height: 640, child: busca),
    ),
  );
}

class _ProdutoSearch extends StatefulWidget {
  const _ProdutoSearch({required this.produtos});
  final List<Produto> produtos;

  @override
  State<_ProdutoSearch> createState() => _ProdutoSearchState();
}

class _ProdutoSearchState extends State<_ProdutoSearch> {
  final _busca = TextEditingController();
  late List<Produto> _todos = [
    for (final p in widget.produtos)
      if (p.id != null) p,
  ];
  late List<Produto> _visiveis = _todos;

  @override
  void didUpdateWidget(covariant _ProdutoSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _todos = [
      for (final p in widget.produtos)
        if (p.id != null) p,
    ];
    _filtrar(_busca.text);
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  void _filtrar(String texto) {
    final q = texto.trim().toLowerCase();
    setState(
      () => _visiveis = q.isEmpty
          ? _todos
          : _todos
                .where(
                  (p) =>
                      p.nome.toLowerCase().contains(q) ||
                      p.codigoInterno.toLowerCase().contains(q) ||
                      p.codigosBarras.any((c) => c.codigo.contains(q)),
                )
                .toList(),
    );
  }

  Future<void> _ler() async {
    final codigo = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScannerPage()),
    );
    if (codigo == null || !mounted) return;
    final achados = _todos
        .where((p) => p.codigosBarras.any((c) => c.codigo == codigo))
        .toList();
    if (achados.length == 1) {
      Navigator.pop(context, achados.single.id);
      return;
    }
    _busca.text = codigo;
    _filtrar(codigo);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final desktop = !AppBreakpoints.isMobile(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            desktop ? AppSpacing.xl : 0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _busca,
                  autofocus: desktop,
                  textInputAction: TextInputAction.search,
                  onChanged: _filtrar,
                  decoration: const InputDecoration(
                    labelText: 'Buscar produto',
                    hintText: 'Nome, SKU ou código',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              if (!kIsWeb)
                IconButton(
                  tooltip: 'Ler código de barras',
                  onPressed: _ler,
                  icon: const Icon(Icons.qr_code_scanner),
                ),
            ],
          ),
        ),
        Expanded(
          child: _visiveis.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Text(
                      'Nenhum produto com "${_busca.text.trim()}".',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  itemCount: _visiveis.length,
                  separatorBuilder: (_, _) =>
                      const Divider(indent: AppSpacing.xl),
                  itemBuilder: (context, i) {
                    final p = _visiveis[i];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xl,
                      ),
                      title: Text(
                        p.nome,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text('SKU ${p.codigoInterno}'),
                      onTap: () => Navigator.pop(context, p.id),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
