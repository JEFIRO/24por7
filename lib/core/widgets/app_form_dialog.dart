import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Abre um formulário curto do jeito certo para a largura: no celular, folha
/// inferior que sobe com o teclado; no tablet e no desktop, diálogo.
///
/// Use com [AppFormDialog] no [builder]; o mesmo widget se desenha como folha
/// ou como diálogo conforme a rota em que está.
Future<T?> showAppForm<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  if (AppBreakpoints.isMobile(context)) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: dismissible,
      enableDrag: dismissible,
      builder: builder,
    );
  }
  return showDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    builder: builder,
  );
}

/// Formulário curto com título, conteúdo e ações. Em diálogo, é um
/// [AlertDialog] rolável; em folha inferior, as ações ficam lado a lado com
/// a principal em largura cheia, ao alcance do polegar, e o conteúdo rola
/// acima do teclado.
class AppFormDialog extends StatelessWidget {
  const AppFormDialog({
    required this.title,
    required this.content,
    this.actions = const [],
    super.key,
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (ModalRoute.of(context) is! ModalBottomSheetRoute) {
      return AlertDialog(
        scrollable: true,
        title: title,
        content: content,
        actions: actions,
      );
    }
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DefaultTextStyle.merge(
              style: theme.textTheme.titleLarge,
              child: Semantics(header: true, child: title),
            ),
            const SizedBox(height: AppSpacing.lg),
            content,
            if (actions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              // A ação principal (a última) ocupa o resto da largura e as
              // secundárias ficam no tamanho do rótulo. Com fonte grande do
              // sistema não cabe numa linha: empilha com a principal em cima.
              if (MediaQuery.textScalerOf(context).scale(1) > 1.1)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, action) in actions.reversed.indexed) ...[
                      if (i > 0) const SizedBox(height: AppSpacing.xs),
                      action,
                    ],
                  ],
                )
              else
                Row(
                  children: [
                    for (final (i, action) in actions.indexed) ...[
                      if (i > 0) const SizedBox(width: AppSpacing.sm),
                      if (i == actions.length - 1)
                        Expanded(child: action)
                      else
                        action,
                    ],
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
