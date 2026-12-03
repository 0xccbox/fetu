import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/subscription_node.dart';

/// Ведущие эмодзи-флаги в названии: флаг показывает отдельный виджет.
final _leadingFlags =
    RegExp(r'^(?:[\u{1F1E6}-\u{1F1FF}]{2}\s*)+', unicode: true);

/// Убирает ведущие эмодзи-флаги из названия сервера.
String stripLeadingFlags(String raw) =>
    raw.replaceFirst(_leadingFlags, '').trim();

/// Название узла без дублирующего флага, с fallback на идентификатор.
String serverDisplayName(SubscriptionNode node) {
  final name = stripLeadingFlags(node.name);
  return name.isEmpty ? node.id : name;
}

/// Название узла в контексте списка: при коллизии одинаковых названий
/// добавляет различитель — город, иначе хост, иначе хвост id.
///
/// Без коллизии возвращается обычное [serverDisplayName], чтобы список
/// оставался минималистичным (AGENTS.md, правило 19).
String serverDisplayNameIn(
  SubscriptionNode node,
  Iterable<SubscriptionNode> siblings,
) {
  final base = serverDisplayName(node);
  final collision = siblings.any(
    (other) => !identical(other, node) && serverDisplayName(other) == base,
  );
  if (!collision) return base;

  final city = node.city?.trim() ?? '';
  if (city.isNotEmpty) return '$base · $city';

  final host = node.primaryAddress ?? '';
  if (host.isNotEmpty) return '$base · $host';

  final id = node.id;
  return '$base · ${id.length > 6 ? id.substring(id.length - 6) : id}';
}

/// Подпись advanced-карточки: город; для одноканальных узлов — ещё и
/// протокол (мульти-канальные показывают его в меню `NodeProtocolMenu`).
String? advancedNodeSubtitle(SubscriptionNode node) {
  final city = node.city?.trim() ?? '';
  final protocols = node.supportedProtocolTypes;
  final protocol = protocols.length == 1 ? protocols.single.displayName : '';
  final parts = [
    if (city.isNotEmpty) city,
    if (protocol.isNotEmpty) protocol,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Проверяет и нормализует двухбуквенный код страны.
String? normalizeCountryCode(String? country) {
  final code = country?.trim().toUpperCase();
  if (code == null || !RegExp(r'^[A-Z]{2}$').hasMatch(code)) return null;
  return code;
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
    // AssetBundle кэширует индекс, а archive распаковывает PNG по запросу.
    final flags = DefaultAssetBundle.of(context).loadStructuredBinaryData(
      _flagArchive,
      (data) => ZipDecoder().decodeBytes(Uint8List.sublistView(data)),
    );
    return FutureBuilder<Archive>(
      future: flags,
      builder: (context, snapshot) {
        final bytes =
            snapshot.data?.findFile('${code.toLowerCase()}.png')?.content;
        if (bytes is! List<int>) return fallback;
        return Image.memory(
          bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => fallback,
        );
      },
    );
  }
}
