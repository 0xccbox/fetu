import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../../l10n/app_localizations.dart';
import 'locale_resolution.dart';

/// Экран аварийного восстановления при сбое инициализации хранилища или DI.
///
/// Не зависит от сервис-локатора `sl`, Hive или сети: показывает понятное
/// объяснение, обезличенный код ошибки и две безопасные кнопки восстановления.
class StartupRecoveryApp extends StatefulWidget {
  /// Создаёт корневой виджет восстановления.
  const StartupRecoveryApp({
    super.key,
    required this.error,
    required this.onRetry,
    required this.onResetAndRetry,
    required this.onResetSecureStorageAndRetry,
  });

  /// Перехваченная ошибка инициализации до первого кадра.
  final Object error;

  /// Повторная попытка обычного запуска.
  final Future<void> Function() onRetry;

  /// Сброс локального кеша настроек Hive без удаления защищённых подписок.
  final Future<void> Function() onResetAndRetry;

  /// Сброс повреждённого защищённого хранилища и повторный запуск.
  final Future<void> Function() onResetSecureStorageAndRetry;

  @override
  State<StartupRecoveryApp> createState() => _StartupRecoveryAppState();
}

class _StartupRecoveryAppState extends State<StartupRecoveryApp> {
  bool _busy = false;

  Future<void> _runAction(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmResetSecureStorage(
    BuildContext context,
    AppLocalizations l10n,
    Color errorColor,
  ) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.subProtectedResetTitle),
        content: Text(l10n.subProtectedResetBody),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: errorColor),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.subProtectedResetConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runAction(widget.onResetSecureStorageAndRetry);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fetu',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: ThemeMode.system,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveFetuLocale,
      scrollBehavior: const AppScrollBehavior(),
      home: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context)!;
          final errorColor = AppColors.errorFor(Theme.of(context).brightness);
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: errorColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Icon(
                              Icons.storage_rounded,
                              size: 32,
                              color: errorColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          l10n.startupRecoveryTitle,
                          textAlign: TextAlign.center,
                          style: AppTypography.h3.copyWith(
                            color: context.palette.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.startupRecoverySubtitle,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySmall.copyWith(
                            color: context.palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: context.palette.surfaceVariant,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${l10n.startupRecoveryErrorLabel}: '
                            '${widget.error.runtimeType}',
                            textAlign: TextAlign.center,
                            style: AppTypography.monoSmall.copyWith(
                              color: context.palette.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            autofocus: true,
                            onPressed:
                                _busy ? null : () => _runAction(widget.onRetry),
                            icon: _busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.refresh_rounded),
                            label: Text(l10n.startupRecoveryRetry),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _runAction(widget.onResetAndRetry),
                            icon: const Icon(Icons.cleaning_services_outlined),
                            label: Text(l10n.startupRecoveryReset),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.startupRecoveryResetNote,
                          textAlign: TextAlign.center,
                          style: AppTypography.caption.copyWith(
                            color: context.palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _confirmResetSecureStorage(
                                      context,
                                      l10n,
                                      errorColor,
                                    ),
                            icon: const Icon(Icons.restart_alt_rounded),
                            label: Text(l10n.subProtectedResetAction),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
