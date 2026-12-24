import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:material_ui/material_ui.dart';

/// Открывает полноэкранный сканер QR-кодов и возвращает распознанную строку.
Future<String?> showQrScannerScreen(BuildContext context) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => const FetuSensitiveContent(child: QrScannerScreen()),
      ),
    );

/// Экран сканирования QR-кода подписки или экрана телевизора.
///
/// Декодер — FOSS-библиотека `flutter_zxing` (ZXing-C++ через FFI). Прежний
/// `mobile_scanner` тянул проприетарный Google ML Kit, из-за чего сборка не
/// проходит проверку F-Droid.
class QrScannerScreen extends StatefulWidget {
  /// Создаёт экран сканера.
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  bool _handled = false;
  bool _cameraError = false;

  void _onScan(Code code) {
    if (_handled) return;
    final raw = code.text?.trim();
    if (raw == null || raw.isEmpty) return;
    _handled = true;
    Navigator.of(context).pop<String>(raw);
  }

  void _onScanFailure(Code _) {
    // Кадр без QR — обычная ситуация, сканер продолжает работать.
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.black,
      appBar: AppBar(
        backgroundColor: AppColors.black,
        foregroundColor: AppColors.white,
        title: Text(l10n.subQrScannerTitle),
      ),
      body: _cameraError
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_outlined,
                      size: 44,
                      color: AppColors.white,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.subQrCameraDenied,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMedium
                          .copyWith(color: AppColors.white),
                    ),
                  ],
                ),
              ),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                ReaderWidget(
                  onScan: _onScan,
                  onScanFailure: _onScanFailure,
                  onControllerCreated: (controller, error) {
                    if (error == null || _handled || !mounted) return;
                    setState(() => _cameraError = true);
                  },
                  // Только QR: случайные штрихкоды и EAN с окружающих
                  // предметов не должны закрывать экран.
                  codeFormat: Format.qrCode,
                  // Встроенные кнопки: оставляем только фонарик.
                  showGallery: false,
                  showToggleCamera: false,
                  showFlashlight: true,
                  // Своя рамка вместо встроенной; 0 — декодировать весь кадр,
                  // а не квадрат по центру.
                  showScannerOverlay: false,
                  cropPercent: 0,
                  // Плотный или смазанный QR: тщательный проход важнее
                  // экономии батареи при одиночном сканировании.
                  tryHarder: true,
                  tryDownscale: true,
                  tryInverted: false,
                  scanDelay: const Duration(milliseconds: 300),
                  loading: const ColoredBox(color: AppColors.black),
                ),
                Center(
                  child: IgnorePointer(
                    child: Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppColors.brand,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 88,
                  child: SafeArea(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.overlay,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Text(
                          l10n.subQrScannerHint,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySmall
                              .copyWith(color: AppColors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
