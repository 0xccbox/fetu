import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/subscription_url_policy.dart';
import '../services/vpn_subscription_url.dart';

/// Открывает нижнюю шторку добавления подписки и возвращает URL.
///
/// Шторка прижата к низу экрана: ссылку обычно вставляют, а не набирают.
Future<String?> showAddSubscriptionSheet(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const AddSubscriptionSheet(),
    );

/// Содержимое шторки: ссылка вставляется кнопкой «Вставить из буфера», затем «Загрузить».
///
/// Буфер обмена сам не читается: на Android 13+ это показывает системное
/// уведомление поверх шторки. Чистая форма: возвращает URL через
/// [Navigator.pop]; загрузка и парсинг остаются в контроллере.
class AddSubscriptionSheet extends StatefulWidget {
  /// Создаёт шторку.
  const AddSubscriptionSheet({super.key});

  @override
  State<AddSubscriptionSheet> createState() => _AddSubscriptionSheetState();
}

class _AddSubscriptionSheetState extends State<AddSubscriptionSheet> {
  final _urlController = TextEditingController();
  String? _urlError;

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

  void _submit() {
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
    Navigator.of(context).pop<String>(url);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.subDialogAddTitle, style: AppTypography.h3),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.subDialogHint,
            style: AppTypography.bodySmall
                .copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _urlController,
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
              onPressed: _pasteFromClipboard,
              icon: const Icon(Icons.content_paste_rounded, size: 18),
              label: Text(l10n.subPasteTooltip),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
            onPressed: _submit,
            icon: const Icon(Icons.download_rounded),
            label: Text(l10n.subDialogLoad),
          ),
        ],
      ),
    );
  }
}
