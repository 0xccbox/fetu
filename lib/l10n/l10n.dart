import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

/// Короткий доступ к переводам из любого виджета: `context.l10n.settingsTitle`.
extension AppLocalizationsContext on BuildContext {
  /// Текущие переводы для активной локали.
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
