import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/server_name.dart';
import '../../../l10n/app_localizations.dart';
import '../models/subscription_node.dart';

export '../../../core/utils/server_name.dart' show stripLeadingFlags;

/// Название узла без дублирующего флага, с fallback на идентификатор.
///
/// Стандартные названия стран показываются на языке интерфейса
/// ([languageCode]): например, «Латвия» → `Latvia` в английской локали.
/// Произвольные имена серверов провайдера остаются как есть.
String serverDisplayName(
  SubscriptionNode node, {
  String languageCode = '',
}) {
  final name = stripLeadingFlags(node.name);
  final base = name.isEmpty ? node.id : name;
  return _localizedCountryDisplayName(base, node.country, languageCode);
}

/// Локализованное название страны по ISO-2 коду (или сам код, если неизвестен).
String countryDisplayName(String code, String languageCode) {
  final normalized = normalizeCountryCode(code);
  if (normalized == null) return code;
  final names = _countryNamesFor(normalized);
  return names[languageCode] ?? names['en'] ?? normalized;
}

String _localizedCountryDisplayName(
  String base,
  String? country,
  String languageCode,
) {
  if (languageCode != 'ru' &&
      languageCode != 'en' &&
      languageCode != 'ur' &&
      languageCode != 'tr' &&
      languageCode != 'fa' &&
      languageCode != 'ar' &&
      languageCode != 'kk') {
    return base;
  }
  final code = normalizeCountryCode(country);
  if (code == null) return base;
  final names = _countryNamesFor(code);
  // Переводим только стандартное название страны, а не произвольную метку
  // вроде «Latvia Premium»: она может значить для провайдера что-то своё.
  if (!names.values.any((name) => name == base)) return base;
  return names[languageCode] ?? base;
}

final Map<String, Map<String, String?>> _countryNamesCache =
    <String, Map<String, String?>>{};

Map<String, String?> _countryNamesFor(String code) =>
    _countryNamesCache.putIfAbsent(
      code,
      () => {
        for (final locale in const ['ru', 'en', 'ur', 'tr', 'fa', 'ar', 'kk'])
          locale: _countryNameForCode(
            code,
            lookupAppLocalizations(Locale(locale)),
          ),
      },
    );

String? _countryNameForCode(String code, AppLocalizations l10n) =>
    switch (code) {
      'DE' => l10n.serverCountryGermany,
      'LV' => l10n.serverCountryLatvia,
      'NL' => l10n.serverCountryNetherlands,
      'JP' => l10n.serverCountryJapan,
      'US' => l10n.serverCountryUS,
      'RU' => l10n.serverCountryRussia,
      'FR' => l10n.serverCountryFrance,
      'FI' => l10n.serverCountryFinland,
      'GB' => l10n.serverCountryUK,
      'KZ' => l10n.serverCountryKazakhstan,
      'SG' => l10n.serverCountrySingapore,
      _ => null,
    };

/// Название узла в контексте списка: при коллизии одинаковых названий
/// добавляет различитель — город, иначе хост, иначе хвост id.
///
/// Без коллизии возвращается обычное [serverDisplayName], чтобы список
/// оставался минималистичным (AGENTS.md, правило 19).
String serverDisplayNameIn(
  SubscriptionNode node,
  Iterable<SubscriptionNode> siblings, {
  String languageCode = '',
}) {
  final base = serverDisplayName(node, languageCode: languageCode);
  final collision = siblings.any(
    (other) =>
        !identical(other, node) &&
        serverDisplayName(other, languageCode: languageCode) == base,
  );
  return _formatDisplayName(node, base, collision: collision);
}

/// Вычисляет отображаемые имена всех узлов [nodes] за линейное время O(N).
List<String> serverDisplayNamesIn(
  List<SubscriptionNode> nodes, {
  String languageCode = '',
}) {
  final counts = <String, int>{};
  final bases = <String>[];
  for (final node in nodes) {
    final base = serverDisplayName(node, languageCode: languageCode);
    bases.add(base);
    counts[base] = (counts[base] ?? 0) + 1;
  }
  return [
    for (var i = 0; i < nodes.length; i++)
      _formatDisplayName(
        nodes[i],
        bases[i],
        collision: (counts[bases[i]] ?? 0) > 1,
      ),
  ];
}

String _formatDisplayName(
  SubscriptionNode node,
  String base, {
  required bool collision,
}) {
  if (!collision) return base;

  final city = node.city?.trim() ?? '';
  if (city.isNotEmpty) return '$base · $city';

  final host = node.primaryAddress ?? '';
  if (host.isNotEmpty) return '$base · $host';

  final id = node.id;
  return '$base · ${id.length > 6 ? id.substring(id.length - 6) : id}';
}

/// Проверяет и нормализует двухбуквенный ASCII-код страны.
String? normalizeCountryCode(String? country) {
  final raw = country?.trim();
  if (raw == null || raw.length != 2) return null;
  final first = raw.codeUnitAt(0);
  final second = raw.codeUnitAt(1);
  final firstIsLetter =
      (first >= 0x41 && first <= 0x5A) || (first >= 0x61 && first <= 0x7A);
  final secondIsLetter =
      (second >= 0x41 && second <= 0x5A) || (second >= 0x61 && second <= 0x7A);
  if (!firstIsLetter || !secondIsLetter) return null;
  return String.fromCharCodes([
    first >= 0x61 ? first - 0x20 : first,
    second >= 0x61 ? second - 0x20 : second,
  ]);
}

/// Флаг страны, с локальным изображением на Windows и глобусом без кода.
class CountryFlag extends StatelessWidget {
  /// Создаёт флаг заданного размера.
  const CountryFlag({
    super.key,
    required this.country,
    this.size = 32,
    this.fallbackColor,
  });

  /// Двухбуквенный код страны от провайдера.
  final String? country;

  /// Размер глифа в логических пикселях.
  final double size;

  /// Цвет иконки глобуса на акцентной поверхности.
  final Color? fallbackColor;

  static const _flagArchive = 'assets/images/country-flags.zip';
  static final Map<String, Uint8List> _flagBytesCache = <String, Uint8List>{};

  static Uint8List? _bytesFor(Archive archive, String code) {
    final key = code.toLowerCase();
    final cached = _flagBytesCache[key];
    if (cached != null) return cached;
    final raw = archive.findFile('$key.png')?.content;
    if (raw is! List<int>) return null;
    final bytes = raw is Uint8List ? raw : Uint8List.fromList(raw);
    _flagBytesCache[key] = bytes;
    return bytes;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final code = normalizeCountryCode(country);
    final fallback = Icon(
      Icons.public_rounded,
      size: size,
      color: fallbackColor ?? theme.colorScheme.onSurfaceVariant,
    );
    final Widget flag;
    if (code == null) {
      flag = fallback;
    } else if (theme.platform == TargetPlatform.windows) {
      flag = _buildLocalFlag(context, code, fallback);
    } else {
      flag = Text(
        String.fromCharCodes(code.codeUnits.map((unit) => 0x1F1E6 + unit - 65)),
        textScaler: TextScaler.noScaling,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(fontSize: size, height: 1),
      );
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size * 1.25,
        child: Center(child: flag),
      ),
    );
  }

  Widget _buildLocalFlag(BuildContext context, String code, Widget fallback) {
    final cachedBytes = _flagBytesCache[code.toLowerCase()];
    if (cachedBytes != null) {
      return Image.memory(
        cachedBytes,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    // AssetBundle кэширует распакованный архив; _flagBytesCache кэширует PNG.
    final flags = DefaultAssetBundle.of(context).loadStructuredBinaryData(
      _flagArchive,
      (data) => ZipDecoder().decodeBytes(Uint8List.sublistView(data)),
    );
    return FutureBuilder<Archive>(
      future: flags,
      builder: (context, snapshot) {
        final archive = snapshot.data;
        if (archive == null) return fallback;
        final bytes = _bytesFor(archive, code);
        if (bytes == null) return fallback;
        return Image.memory(
          bytes,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => fallback,
        );
      },
    );
  }
}
