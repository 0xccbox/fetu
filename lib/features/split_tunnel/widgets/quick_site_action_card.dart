import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';
import 'routing_section_parts.dart';

/// Лёгкая строка поиска и быстрого добавления сайта (без вложенных рамок).
///
/// Принимает и названия на русском/английском, и домены/ссылки — префикс
/// `https://` вводить не нужно.
class QuickSiteActionCard extends StatefulWidget {
  /// Создаёт поисковую строку вкладки «Сайты».
  const QuickSiteActionCard({
    super.key,
    required this.onQueryChanged,
    this.onSubmitted,
    this.enabled = true,
  });

  /// Колбэк изменения текста поиска.
  final ValueChanged<String> onQueryChanged;

  /// Колбэк нажатия Done/Enter на клавиатуре.
  final ValueChanged<String>? onSubmitted;

  /// Активно ли поле ввода.
  final bool enabled;

  @override
  State<QuickSiteActionCard> createState() => _QuickSiteActionCardState();
}

class _QuickSiteActionCardState extends State<QuickSiteActionCard> {
  final TextEditingController _inputController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _clear() {
    _inputController.clear();
    setState(() => _query = '');
    widget.onQueryChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final hasQuery = _query.trim().isNotEmpty;

    return Opacity(
      opacity: widget.enabled ? 1.0 : 0.45,
      child: ExcludeFocus(
        excluding: !widget.enabled,
        child: RoutingSurfaceCard(
          borderRadius: 16,
          child: DpadSingleLineFieldScope(
            controller: _inputController,
            child: TextField(
              controller: _inputController,
              enabled: widget.enabled,
              onChanged: (value) {
                setState(() => _query = value);
                widget.onQueryChanged(value);
              },
              onSubmitted: widget.enabled ? widget.onSubmitted : null,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                filled: false,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: hasQuery
                    ? IconButton(
                        tooltip: l10n.actionClear,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: widget.enabled ? _clear : null,
                      )
                    : null,
                hintText: l10n.routingQuickInputHint,
                hintStyle: AppTypography.bodySmall.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
