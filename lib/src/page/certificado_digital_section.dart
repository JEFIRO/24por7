import 'package:app_24por7/core/formatters/error_message.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/app_form_dialog.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_content.dart';
import '../../core/widgets/app_feedback.dart';
import '../../core/widgets/status_badge.dart';
import '../model/api_client.dart';
import '../model/certificado_digital_repository.dart';
import 'configuracoes_page.dart' show PickedImage;

Future<PickedImage?> _pickPfx() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pfx', 'p12'],
  );
  if (file == null) return null;
  return (bytes: await file.readAsBytes(), name: file.name);
}

/// Certificado A1 da Empresa: com ele, a entrada por NF-e busca o XML direto
/// na SEFAZ pela chave de acesso, sem pedir o arquivo ao fornecedor.
class CertificadoDigitalSection extends StatefulWidget {
  const CertificadoDigitalSection({
    super.key,
    this.repository,
    this.pickFile = _pickPfx,
  });
  final CertificadoDigitalRepository? repository;

  /// Seletor do arquivo .pfx; substituível nos testes.
  final Future<PickedImage?> Function() pickFile;

  @override
  State<CertificadoDigitalSection> createState() =>
      _CertificadoDigitalSectionState();
}

class _CertificadoDigitalSectionState extends State<CertificadoDigitalSection> {
  late final CertificadoDigitalRepository _repository =
      widget.repository ?? CertificadoDigitalRepository();

  CertificadoDigital? _certificado;
  String? _error;
  bool _busy = false;

  bool get _admin => _repository.client.authenticatedUser?['role'] == 'ADMIN';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await _repository.buscar();
      if (mounted) setState(() => _certificado = c);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    }
  }

  static String _message(Object error) =>
      error is ApiException ? error.friendlyMessage : errorMessage(error);

  Future<void> _enviar() async {
    final messenger = ScaffoldMessenger.of(context);
    final PickedImage? picked;
    try {
      picked = await widget.pickFile();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
      return;
    }
    if (picked == null || !mounted) return;
    final senha = await showAppForm<String>(
      context: context,
      builder: (_) => _SenhaDialog(arquivo: picked!.name),
    );
    if (senha == null || senha.isEmpty) return;
    setState(() => _busy = true);
    try {
      final c = await _repository.enviar(picked.bytes, picked.name, senha);
      if (mounted) setState(() => _certificado = c);
      messenger.showSnackBar(
        const SnackBar(content: Text('Certificado digital salvo')),
      );
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(_message(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remover() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remover certificado?'),
        content: const Text(
          'A busca de NF-e na SEFAZ fica indisponível até enviar outro '
          'certificado. As notas já importadas não mudam.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final c = await _repository.remover();
      if (mounted) setState(() => _certificado = c);
      messenger.showSnackBar(
        const SnackBar(content: Text('Certificado removido')),
      );
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(_message(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _data(DateTime? v) {
    if (v == null) return '—';
    final d = v.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  static String _cnpj(String? v) {
    final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
    if (d.length != 14) return v ?? '';
    return '${d.substring(0, 2)}.${d.substring(2, 5)}.${d.substring(5, 8)}/'
        '${d.substring(8, 12)}-${d.substring(12)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = _certificado;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionTitle(
          'Certificado digital A1',
          subtitle:
              'Com o e-CNPJ da Empresa, a entrada por NF-e busca a nota na '
              'SEFAZ só pela chave de acesso.',
        ),
        const SizedBox(height: AppSpacing.md),
        if (_error != null)
          AppBanner(tone: AppStatusTone.critical, message: _error!)
        else if (c == null)
          const LinearProgressIndicator()
        else ...[
          if (!c.servidorConfigurado)
            const AppBanner(
              tone: AppStatusTone.warning,
              message:
                  'O servidor ainda não está preparado para guardar '
                  'certificados (falta a chave CERTIFICADO_DIGITAL_KEY).',
            ),
          if (c.cadastrado) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.titular ?? 'Certificado A1',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'CNPJ ${_cnpj(c.cnpj)} · válido até '
                        '${_data(c.validoAte)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                AppStatusBadge(
                  label: c.vencido
                      ? 'Vencido'
                      : c.venceEmBreve
                      ? 'Vence em breve'
                      : 'Ativo',
                  tone: c.vencido
                      ? AppStatusTone.critical
                      : c.venceEmBreve
                      ? AppStatusTone.warning
                      : AppStatusTone.success,
                ),
              ],
            ),
          ] else
            Text(
              'Nenhum certificado cadastrado. Sem ele, a NF-e entra pelo '
              'arquivo XML enviado pelo fornecedor.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          if (_admin)
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  key: const Key('certificado-enviar'),
                  onPressed: _busy || !c.servidorConfigurado ? null : _enviar,
                  icon: AppBusyIcon(busy: _busy, icon: Icons.upload_file),
                  label: Text(
                    c.cadastrado ? 'Substituir certificado' : 'Enviar .pfx',
                  ),
                ),
                if (c.cadastrado)
                  TextButton.icon(
                    onPressed: _busy ? null : _remover,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remover'),
                  ),
              ],
            )
          else
            Text(
              'Só o administrador da Empresa envia ou troca o certificado.',
              style: theme.textTheme.bodySmall,
            ),
        ],
      ],
    );
  }
}

class _SenhaDialog extends StatefulWidget {
  const _SenhaDialog({required this.arquivo});
  final String arquivo;

  @override
  State<_SenhaDialog> createState() => _SenhaDialogState();
}

class _SenhaDialogState extends State<_SenhaDialog> {
  final _senha = TextEditingController();
  bool _oculta = true;

  @override
  void dispose() {
    _senha.dispose();
    super.dispose();
  }

  void _ok() => Navigator.pop(context, _senha.text);

  @override
  Widget build(BuildContext context) => AppFormDialog(
    title: const Text('Senha do certificado'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.arquivo, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: AppSpacing.md),
        TextField(
          key: const Key('certificado-senha'),
          controller: _senha,
          obscureText: _oculta,
          autofocus: true,
          onSubmitted: (_) => _ok(),
          decoration: InputDecoration(
            labelText: 'Senha do arquivo .pfx',
            helperText: 'Fica guardada criptografada no servidor.',
            suffixIcon: IconButton(
              tooltip: _oculta ? 'Mostrar' : 'Ocultar',
              onPressed: () => setState(() => _oculta = !_oculta),
              icon: Icon(_oculta ? Icons.visibility : Icons.visibility_off),
            ),
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _ok, child: const Text('Enviar')),
    ],
  );
}
