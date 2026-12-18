/// Каталог популярных программ компьютера: человеческие названия, алиасы для
/// поиска (включая русские) и связанные службы/процессы.
///
/// Каталог обогащает список установленных программ и помогает покрыть службы,
/// которые живут в соседних папках или запускаются под другими именами.
library;

import 'package:meta/meta.dart';

/// Описание известной программы компьютера.
@immutable
class DesktopAppPreset {
  /// Создаёт запись каталога.
  const DesktopAppPreset({
    required this.id,
    required this.name,
    this.aliases = const <String>[],
    this.processNames = const <String>[],
  });

  /// Стабильный идентификатор (`steam`, `discord`).
  final String id;

  /// Отображаемое название бренда.
  final String name;

  /// Поисковые синонимы на русском и английском.
  final List<String> aliases;

  /// Известные имена процессов Windows и Linux (включая службы и помощников).
  final List<String> processNames;
}

/// Каталог известных программ компьютера.
abstract final class DesktopAppCatalog {
  /// Популярные программы (браузеры, мессенджеры, игры, лаунчеры, утилиты).
  static const List<DesktopAppPreset> presets = <DesktopAppPreset>[
    DesktopAppPreset(
      id: 'steam',
      name: 'Steam',
      aliases: ['стим', 'steam', 'кс', 'cs2', 'кс2', 'dota 2', 'дота', 'valve'],
      processNames: [
        'steam.exe',
        'steamwebhelper.exe',
        'steamservice.exe',
        'steamerrorreporter.exe',
        'GameOverlayUI.exe',
        'GameOverlayUI64.exe',
        'steam',
        'steamwebhelper',
        'steamerrorreporter',
      ],
    ),
    DesktopAppPreset(
      id: 'discord',
      name: 'Discord',
      aliases: ['дискорд', 'дс', 'discord'],
      processNames: [
        'Discord.exe',
        'DiscordPTB.exe',
        'DiscordCanary.exe',
        'DiscordOverlay.exe',
        'Update.exe',
        'Discord',
      ],
    ),
    DesktopAppPreset(
      id: 'chrome',
      name: 'Google Chrome',
      aliases: ['хром', 'гугл хром', 'chrome', 'google chrome'],
      processNames: [
        'chrome.exe',
        'chrome_proxy.exe',
        'chrome',
        'google-chrome',
      ],
    ),
    DesktopAppPreset(
      id: 'firefox',
      name: 'Firefox',
      aliases: ['фаерфокс', 'файрфокс', 'firefox', 'лиса'],
      processNames: ['firefox.exe', 'firefox'],
    ),
    DesktopAppPreset(
      id: 'edge',
      name: 'Microsoft Edge',
      aliases: ['эдж', 'edge', 'microsoft edge'],
      processNames: ['msedge.exe', 'msedge_proxy.exe', 'msedge'],
    ),
    DesktopAppPreset(
      id: 'yandex_browser',
      name: 'Яндекс Браузер',
      aliases: ['яндекс', 'яндекс браузер', 'yandex', 'yandex browser'],
      processNames: ['browser.exe', 'yandex_browser', 'yandex-browser'],
    ),
    DesktopAppPreset(
      id: 'opera',
      name: 'Opera',
      aliases: ['опера', 'opera'],
      processNames: ['opera.exe', 'opera'],
    ),
    DesktopAppPreset(
      id: 'brave',
      name: 'Brave',
      aliases: ['брейв', 'brave'],
      processNames: ['brave.exe', 'brave', 'brave-browser'],
    ),
    DesktopAppPreset(
      id: 'telegram',
      name: 'Telegram',
      aliases: ['телеграм', 'телега', 'тг', 'telegram'],
      processNames: ['Telegram.exe', 'telegram-desktop', 'telegram'],
    ),
    DesktopAppPreset(
      id: 'whatsapp',
      name: 'WhatsApp',
      aliases: ['ватсап', 'вотсап', 'ватцап', 'whatsapp'],
      processNames: ['WhatsApp.exe', 'WhatsApp'],
    ),
    DesktopAppPreset(
      id: 'epic_games',
      name: 'Epic Games Launcher',
      aliases: ['эпик', 'эпик геймс', 'epic', 'epic games'],
      processNames: [
        'EpicGamesLauncher.exe',
        'EpicWebHelper.exe',
        'EpicOnlineServicesUserHelper.exe',
      ],
    ),
    DesktopAppPreset(
      id: 'ea_app',
      name: 'EA app',
      aliases: ['еа', 'ориджин', 'ea', 'origin'],
      processNames: [
        'EADesktop.exe',
        'EAapp.exe',
        'Origin.exe',
        'EABackgroundService.exe',
      ],
    ),
    DesktopAppPreset(
      id: 'battlenet',
      name: 'Battle.net',
      aliases: ['батлнет', 'близзард', 'battlenet', 'battle.net'],
      processNames: [
        'Battle.net.exe',
        'Battle.net Launcher.exe',
        'Agent.exe',
      ],
    ),
    DesktopAppPreset(
      id: 'zoom',
      name: 'Zoom',
      aliases: ['зум', 'zoom'],
      processNames: ['Zoom.exe', 'zoom'],
    ),
    DesktopAppPreset(
      id: 'spotify',
      name: 'Spotify',
      aliases: ['спотифай', 'споти', 'spotify'],
      processNames: ['Spotify.exe', 'spotify'],
    ),
    DesktopAppPreset(
      id: 'obs',
      name: 'OBS Studio',
      aliases: ['обс', 'obs', 'obs studio'],
      processNames: ['obs64.exe', 'obs32.exe', 'obs'],
    ),
    DesktopAppPreset(
      id: 'qbittorrent',
      name: 'qBittorrent',
      aliases: ['кьюторрент', 'торрент', 'qbittorrent'],
      processNames: ['qbittorrent.exe', 'qbittorrent'],
    ),
    DesktopAppPreset(
      id: 'utorrent',
      name: 'µTorrent',
      aliases: ['юторрент', 'utorrent'],
      processNames: ['uTorrent.exe', 'uTorrentWeb.exe', 'utorrent'],
    ),
    DesktopAppPreset(
      id: 'vscode',
      name: 'Visual Studio Code',
      aliases: ['вс код', 'vs code', 'vscode', 'code'],
      processNames: ['Code.exe', 'code'],
    ),
    DesktopAppPreset(
      id: 'anydesk',
      name: 'AnyDesk',
      aliases: ['анидеск', 'anydesk'],
      processNames: ['AnyDesk.exe', 'anydesk'],
    ),
    DesktopAppPreset(
      id: 'skype',
      name: 'Skype',
      aliases: ['скайп', 'skype'],
      processNames: ['Skype.exe', 'skype'],
    ),
  ];

  static final Map<String, DesktopAppPreset> _byProcess = {
    for (final preset in presets)
      for (final process in preset.processNames) process.toLowerCase(): preset,
  };

  static final Map<String, DesktopAppPreset> _byId = {
    for (final preset in presets) preset.id: preset,
  };

  /// Находит известную программу по имени процесса (без учёта регистра).
  static DesktopAppPreset? forProcess(String processName) =>
      _byProcess[processName.trim().toLowerCase()];

  /// Находит программу по идентификатору каталога.
  static DesktopAppPreset? byId(String id) => _byId[id];

  /// Слова для поиска: название, алиасы и имена процессов.
  static List<String> searchTerms({
    required DesktopAppPreset? preset,
    required String label,
    required List<String> processNames,
  }) {
    final seen = <String>{};
    final result = <String>[];
    for (final term in [
      label,
      if (preset != null) preset.name,
      ...?preset?.aliases,
      ...processNames,
    ]) {
      final clean = term.trim();
      if (clean.isEmpty) continue;
      if (seen.add(clean.toLowerCase())) result.add(clean);
    }
    return List.unmodifiable(result);
  }
}
