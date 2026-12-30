part of 'cabinet_devices_sheet.dart';

/// Выданная ссылка нового устройства: показывается один раз.
class _IssuedBox extends StatelessWidget {
  const _IssuedBox({required this.url, required this.onDone});

  final String url;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceVariant.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.cabinetDeviceIssued,
            style:
                AppTypography.labelMedium.copyWith(color: palette.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.cabinetDeviceIssuedHint,
            style: AppTypography.caption.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.tonalIcon(
                icon: const Icon(Icons.copy, size: 17),
                label: Text(l10n.cabinetDeviceCopyLink),
                onPressed: () async {
                  await copySensitiveText(url);
                  if (context.mounted) {
                    AppNoticeHost.show(
                      context,
                      AppNoticeData(
                        message: l10n.subLinkCopiedSafely,
                        icon: Icons.copy_rounded,
                      ),
                    );
                  }
                },
              ),
              TextButton(onPressed: onDone, child: Text(l10n.commonClose)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Диалог ввода имени устройства; сам владеет контроллером текста, поэтому
/// освобождает его только после завершения анимации закрытия.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _text =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title),
      content: DpadSingleLineFieldScope(
        controller: _text,
        child: TextField(
          controller: _text,
          autofocus: true,
          maxLength: CabinetConstants.maxDeviceNameLength,
          decoration: InputDecoration(labelText: l10n.cabinetDeviceRenameTitle),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_text.text.trim()),
          child: Text(l10n.actionSave),
        ),
      ],
    );
  }
}
