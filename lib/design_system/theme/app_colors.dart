/// Цветовая палитра приложения в стиле production slate.
///
/// Базируется на глубоком navy/slate с холодными акцентами (sky/cyan)
/// и тёплым action-цветом (orange). Никаких пастелей или дефолтного purple.
library;

import 'package:material_ui/material_ui.dart';

/// Цветовая схема с поддержкой светлой и тёмной темы.
class AppColors {
  const AppColors._();

  // ============================================================================
  // БАЗОВЫЕ ЦВЕТА (DARK THEME — ОСНОВНАЯ)
  // ============================================================================

  /// Фон экрана (глубокий slate)
  static const Color darkBackground = Color(0xFF0B0E14);

  /// Поверхности (карточки, модальные окна)
  static const Color darkSurface = Color(0xFF1E293B);

  /// Вторичная поверхность (более светлая)
  static const Color darkSurfaceVariant = Color(0xFF334155);

  /// Основной текст (хрустящий off-white)
  static const Color darkTextPrimary = Color(0xFFF8FAFC);

  /// Вторичный текст (приглушённый)
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  /// Границы (hairline slate)
  static const Color darkBorder = Color(0xFF334155);

  // ============================================================================
  // БАЗОВЫЕ ЦВЕТА (LIGHT THEME — ОПЦИОНАЛЬНАЯ)
  // ============================================================================

  /// Фон экрана (светлый)
  static const Color lightBackground = Color(0xFFF8FAFC);

  /// Поверхности (карточки)
  static const Color lightSurface = Color(0xFFFFFFFF);

  /// Вторичная поверхность
  static const Color lightSurfaceVariant = Color(0xFFF1F5F9);

  /// Основной текст (тёмный)
  static const Color lightTextPrimary = Color(0xFF0F172A);

  /// Вторичный текст
  static const Color lightTextSecondary = Color(0xFF475569);

  /// Границы
  static const Color lightBorder = Color(0xFFE2E8F0);

  // ============================================================================
  // АКЦЕНТНЫЕ ЦВЕТА (УНИВЕРСАЛЬНЫЕ)
  // ============================================================================

  /// Единый бренд-акцент: «активно», «выбрано», главное действие.
  ///
  /// Глубокий королевский изумруд (Royal Emerald) — чистый насыщенный тон
  /// без серой дымки и кислотной яркости. Для тёмной темы — яркий изумруд
  /// `#10B981` ([brand], контраст > 7:1 на `#0B0E14`), для светлой — глубокий
  /// бархатный изумруд `#00684A` ([brandOnLight], контраст > 6.7:1 на белом).
  static const Color brand = Color(0xFF10B981);

  /// Глубокий королевский изумруд для светлой темы (контраст > 6.7:1 на белом).
  static const Color brandOnLight = Color(0xFF00684A);

  /// Бренд-акцент, согласованный с яркостью темы.
  static Color brandFor(Brightness brightness) =>
      brightness == Brightness.dark ? brand : brandOnLight;

  /// Контрастный цвет текста и иконок поверх сплошной заливки [brandFor].
  static Color onBrandFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkBackground : white;

  /// Основной акцент интерфейса (историческое имя, равен [brand]).
  static const Color accentCool = brand;

  /// Светлый изумрудный оттенок бренд-акцента для градиентов и свечения.
  static const Color accentCoolAlt = Color(0xFF34D399);

  /// Мягкий тональный фон бренд-кнопок на тёмной теме.
  static const Color brandContainerDark = Color(0xFF07261C);

  /// Мягкий тональный фон бренд-кнопок на светлой теме.
  static const Color brandContainerLight = Color(0xFFD6F2E7);

  /// Тёплый action-акцент (orange)
  static const Color accentWarm = Color(0xFFF97316);

  /// Альтернативный тёплый акцент (brass)
  static const Color accentWarmAlt = Color(0xFFF59E0B);

  // ============================================================================
  // СЕМАНТИЧЕСКИЕ ЦВЕТА (СТАТУСЫ)
  // ============================================================================

  /// VPN отключён (нейтральный серый)
  static const Color statusDisconnected = Color(0xFF64748B);

  /// VPN подключается (спокойный бренд-зелёный).
  static const Color statusConnecting = brand;

  /// VPN подключён — тот же бренд-акцент, что и «выбрано».
  static const Color statusConnected = brand;

  /// Ошибка (красный)
  static const Color statusError = Color(0xFFEF4444);

  /// Контрастный цвет текста ошибки на светлой поверхности.
  static const Color lightErrorText = Color(0xFFB91C1C);

  /// Цвет ошибки, согласованный с яркостью темы (WCAG AA на светлом фоне).
  static Color errorFor(Brightness brightness) =>
      brightness == Brightness.dark ? statusError : lightErrorText;

  /// Предупреждение (янтарный)
  static const Color statusWarning = Color(0xFFF59E0B);

  /// Контрастный янтарный цвет текста на светлой поверхности (WCAG AA > 6.5:1).
  static const Color lightWarningText = Color(0xFF92400E);

  /// Цвет предупреждения, согласованный с яркостью темы.
  static Color warningFor(Brightness brightness) =>
      brightness == Brightness.dark ? statusWarning : lightWarningText;

  // ============================================================================
  // ПРОТОКОЛЬНЫЕ ИНДИКАТОРЫ
  // ============================================================================

  /// Hysteria2 (UDP, быстрый) — cyan
  static const Color protocolHysteria = Color(0xFF22D3EE);

  /// AmneziaWG (UDP, стелс) — teal
  static const Color protocolAmneziaWG = Color(0xFF14B8A6);

  /// VLESS Reality (TCP, надёжный) — sky
  static const Color protocolReality = Color(0xFF38BDF8);

  /// Тёмный небесно-синий для бейджей на светлом фоне (WCAG AA > 5.8:1).
  static const Color lightInfoText = Color(0xFF0369A1);

  /// Информационный акцент, согласованный с яркостью темы.
  static Color infoFor(Brightness brightness) =>
      brightness == Brightness.dark ? protocolReality : lightInfoText;

  /// NaiveProxy (TCP, универсальный) — orange
  static const Color protocolNaive = Color(0xFFF97316);

  /// Mieru (TCP, резервный) — amber
  static const Color protocolMieru = Color(0xFFF59E0B);

  // ============================================================================
  // ГРАДИЕНТЫ
  // ============================================================================

  /// Прозрачный фон для кнопок поверх градиентных контейнеров.
  static const Color transparent = Colors.transparent;

  /// Чистый белый цвет (иконки на акцентных кнопках, чекбоксы).
  static const Color white = Color(0xFFFFFFFF);

  /// Чистый чёрный цвет (тени, глубокие затенения).
  static const Color black = Color(0xFF000000);

  /// Градиент для кнопки подключения (cyan → sky)
  static const Gradient connectButtonGradient = LinearGradient(
    colors: [accentCoolAlt, accentCool],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Контрастный текст и иконки на голубой/зелёной кнопке подключения.
  static const Color onConnectGradient = darkBackground;

  /// Градиент кнопки «Выбрать сервер» (тёмная тема).
  static const Gradient selectButtonDarkGradient = LinearGradient(
    colors: [Color(0xFF102A43), Color(0xFF183B59)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Градиент кнопки «Выбрать сервер» (светлая тема).
  static const Gradient selectButtonLightGradient = LinearGradient(
    colors: [Color(0xFFE0F2FE), Color(0xFFBAE6FD)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Градиент для статуса "подключено" (глубокий королевский изумруд)
  static const Gradient connectedGradient = LinearGradient(
    colors: [Color(0xFF047857), Color(0xFF005C41)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ============================================================================
  // OVERLAY & EFFECTS
  // ============================================================================

  /// Затемнение для модальных окон (50% прозрачности)
  static const Color overlay = Color(0x80000000);

  /// Лёгкое затемнение (для карточек на hover)
  static const Color hoverOverlay = Color(0x0AFFFFFF);

  /// Мягкая тень для карточек и уведомлений (10% чёрного)
  static const Color shadowSoft = Color(0x1A000000);

  /// Шторка снизу (градиент для shadow)
  static const Gradient bottomSheetGradient = LinearGradient(
    colors: [Color(0x00000000), Color(0x80000000)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
