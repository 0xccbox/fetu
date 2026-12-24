import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Заголовок смыслового блока диагностики внутри раскрытой группы настроек.
///
/// В отличие от прежних «плавающих» карточек, блоки живут в одной карточке
/// группы: заголовок и содержимое выровнены по одной сетке отступов.
class DiagnosticsSectionHeader extends StatelessWidget {
  /// Создаёт заголовок с необязательным пояснением.
  const DiagnosticsSectionHeader(this.title, {super.key, this.subtitle});

  /// Название блока.
  final String title;

  /// Короткое пояснение под названием.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.labelLarge.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle!,
              style: AppTypography.caption.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Мягкая внутренняя область внутри карточки группы настроек.
///
/// Не вложенная карточка, а спокойная подложка: отделяет данные от
/// заголовков и не спорит с общей рамкой группы.
class DiagnosticsWell extends StatelessWidget {
  /// Создаёт подложку с [child] и внутренними отступами [padding].
  const DiagnosticsWell({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  /// Содержимое подложки.
  final Widget child;

  /// Внутренние отступы.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fill = Color.alphaBlend(
      scheme.onSurface.withValues(alpha: 0.045),
      theme.colorScheme.surface,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.onSurface.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Содержимое кнопки диагностики: иконка/спиннер и подпись с переносом.
///
/// Не использует `*.icon`-конструкторы: на экране 320 dp с крупным шрифтом
/// длинная подпись должна переноситься, а не обрезаться.
class DiagnosticsButtonLabel extends StatelessWidget {
  /// Создаёт содержимое кнопки.
  const DiagnosticsButtonLabel({
    super.key,
    required this.icon,
    required this.label,
    this.busy = false,
  });

  /// Иконка действия; при [busy] заменяется спиннером.
  final IconData icon;

  /// Подпись действия.
  final String label;

  /// Идёт ли действие прямо сейчас.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (busy)
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          Icon(icon, size: 18),
        const SizedBox(width: 8),
        Flexible(child: Text(label)),
      ],
    );
  }
}

/// Пара кнопок действий диагностики.
///
/// На обычном экране стоят в ряд равной ширины, а на узком экране или при
/// крупном шрифте становятся столбцом во всю ширину — подписи не обрезаются.
class DiagnosticsActionBar extends StatelessWidget {
  /// Создаёт пару кнопок [first] и [second].
  const DiagnosticsActionBar({
    super.key,
    required this.first,
    required this.second,
  });

  /// Первая кнопка (обычно второстепенное действие).
  final Widget first;

  /// Вторая кнопка (обычно основное действие).
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
        final stack = constraints.maxWidth < 280 || largeText;
        final firstButton = ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: first,
        );
        final secondButton = ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: second,
        );
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              firstButton,
              const SizedBox(height: 8),
              secondButton,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: firstButton),
            const SizedBox(width: 8),
            Expanded(child: secondButton),
          ],
        );
      },
    );
  }
}

/// Раскрывающаяся строка внутри блока диагностики.
///
/// Показывает длинный текст только по желанию пользователя и никогда не
/// уводит кнопки действий вниз за содержимое.
class DiagnosticsDisclosure extends StatefulWidget {
  /// Создаёт раскрывающуюся строку.
  const DiagnosticsDisclosure({
    super.key,
    required this.label,
    required this.expandedLabel,
    required this.child,
    this.horizontalPadding = 12,
  });

  /// Подпись в свёрнутом виде.
  final String label;

  /// Подпись в раскрытом виде (действие «свернуть»).
  final String expandedLabel;

  /// Содержимое, которое показывается после раскрытия.
  final Widget child;

  /// Горизонтальный отступ строки-переключателя.
  final double horizontalPadding;

  @override
  State<DiagnosticsDisclosure> createState() => _DiagnosticsDisclosureState();
}

class _DiagnosticsDisclosureState extends State<DiagnosticsDisclosure> {
  bool _expanded = false;

  void _toggle() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final label = _expanded ? widget.expandedLabel : widget.label;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          label: label,
          excludeSemantics: true,
          onTap: _toggle,
          child: FocusHighlightBox(
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              focusColor: AppColors.transparent,
              borderRadius: BorderRadius.circular(10),
              onTap: _toggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.horizontalPadding,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: AppTypography.labelMedium.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: _expanded ? 0.5 : 0,
                        duration: AppMotion.resolve(context, AppMotion.medium),
                        curve: AppMotion.emphasizedCurve,
                        child: Icon(
                          Icons.expand_more_rounded,
                          size: 22,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        AppCollapse(expanded: _expanded, child: widget.child),
      ],
    );
  }
}
