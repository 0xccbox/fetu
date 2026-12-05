import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/subscription_url_policy.dart';
import '../services/vpn_subscription_url.dart';

/// Общая форма ввода ссылки подписки с кнопкой вставки из буфера и загрузки.
///
/// Используется как на пустом стартовом экране (единое окно без лишней шторки),
/// так и внутри шторки добавления дополнительной подписки.
class SubscriptionUrlForm extends StatefulWidget {
  /// Создаёт форму; [onSubmit] возвращает локализованную ошибку или null.
  const SubscriptionUrlForm({
    super.key,
    required this.onSubmit,
    this.enabled = true,
  });

  /// Колбэк загрузки подписки по очищенному и проверенному URL.
  final Future<String?> Function(String url) onSubmit;

  /// Доступна ли форма для ввода и отправки.
  final bool enabled;

  @override
  State<SubscriptionUrlForm> createState() => _SubscriptionUrlFormState();
}

class _SubscriptionUrlFormState extends State<SubscriptionUrlForm> {
  final _urlController = TextEditingController();
  String? _urlError;
  bool _submitting = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  /// Вставляет ссылку из буфера по нажатию; при неудаче показывает ошибку.
  Future<void> _pasteFromClipboard() async {
    final url = await SubscriptionUrlPolicy.readFromClipboard();
    if (!mounted) return;
    setState(() {
      if (url == null) {
        _urlError = AppLocalizations.of(context)!.subClipboardEmpty;
      } else {
        _urlController.text = url;
        _urlError = null;
      }
    });
  }

  Future<void> _submit() async {
    if (!widget.enabled || _submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final url = VpnSubscriptionUrl.sanitizeUrl(_urlController.text);
    if (url.isEmpty) {
      setState(() => _urlError = l10n.subUrlEmpty);
      return;
    }
    if (!SubscriptionUrlPolicy.isAllowed(url)) {
      setState(() => _urlError = l10n.subUrlScheme);
      return;
    }
    setState(() {
      _urlError = null;
      _submitting = true;
    });
    final error = await widget.onSubmit(url);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (error != null) _urlError = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final interactive = widget.enabled && !_submitting;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _urlController,
          enabled: interactive,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [
            FilteringTextInputFormatter.deny(
              VpnSubscriptionUrl.controlCharsPattern,
            ),
          ],
          decoration: InputDecoration(
            labelText: l10n.subDialogFieldLabel,
            hintText: l10n.subDialogFieldHint,
            errorText: _urlError,
          ),
          onChanged: (_) {
            if (_urlError != null) setState(() => _urlError = null);
          },
          onSubmitted: (_) => _submit(),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: interactive ? _pasteFromClipboard : null,
            icon: const Icon(Icons.content_paste_rounded, size: 18),
            label: Text(l10n.subPasteTooltip),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 52),
            shape: const StadiumBorder(),
          ),
          onPressed: interactive ? _submit : null,
          icon: _submitting
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                )
              : const Icon(Icons.download_rounded),
          label: Text(l10n.subDialogLoad),
        ),
      ],
    );
  }
}
