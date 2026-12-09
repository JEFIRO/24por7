import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../model/mercado_pago_repository.dart';

/// Escolhe uma das Points livres para o Terminal. Devolve o id ou null.
Future<String?> escolherPoint(
  BuildContext context, {
  required String terminalNome,
  required List<MercadoPagoPoint> disponiveis,
}) async {
  if (disponiveis.isEmpty) return null;
  String pointId = disponiveis.first.id;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Vincular Point'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Os pagamentos com cartão em $terminalNome passam a sair pela Point escolhida.',
              ),
              const SizedBox(height: AppSpacing.lg),
              RadioGroup<String>(
                groupValue: pointId,
                onChanged: (value) =>
                    setDialogState(() => pointId = value ?? pointId),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final point in disponiveis)
                      RadioListTile<String>(
                        value: point.id,
                        contentPadding: EdgeInsets.zero,
                        title: Text(point.label),
                        subtitle: point.store == null
                            ? null
                            : Text('Loja ${point.store}'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Vincular'),
          ),
        ],
      ),
    ),
  );
  return confirmed == true ? pointId : null;
}

/// Confirmação para soltar a Point de um Terminal.
Future<bool> confirmarDesvincularPoint(
  BuildContext context, {
  required String pointLabel,
  required String terminalNome,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Desvincular Point?'),
        content: Text(
          '$pointLabel deixa de receber os pagamentos de $terminalNome e fica livre para outro Terminal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Desvincular'),
          ),
        ],
      ),
    ) ==
    true;
