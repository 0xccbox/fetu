import 'package:flutter/material.dart';

import '../models/subscription_node.dart';

/// Ведущие эмодзи-флаги в названии: флаг показывает отдельный виджет.
final _leadingFlags =
    RegExp(r'^(?:[\u{1F1E6}-\u{1F1FF}]{2}\s*)+', unicode: true);

/// Название узла без дублирующего флага, с fallback на идентификатор.
String serverDisplayName(SubscriptionNode node) {
  final name = node.name.replaceFirst(_leadingFlags, '').trim();
  return name.isEmpty ? node.id : name;
}

/// Проверяет и нормализует двухбуквенный код страны.
String? normalizeCountryCode(String? country) {
  final code = country?.trim().toUpperCase();
  if (code == null || !RegExp(r'^[A-Z]{2}$').hasMatch(code)) return null;
  return code;
}

/// Крупный флаг страны; без кода или на Windows — иконка глобуса.
class CountryFlag extends StatelessWidget {
  /// Создаёт флаг заданного размера.
  const CountryFlag({super.key, required this.country, this.size = 32});

  /// Двухбуквенный код страны от провайдера.
  final String? country;

  /// Размер глифа в логических пикселях.
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final code = normalizeCountryCode(country);
    final isWindows = theme.platform == TargetPlatform.windows;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size * 1.25,
        child: Center(
          child: code == null || isWindows
              ? Icon(
                  Icons.public_rounded,
                  size: size,
                  color: theme.colorScheme.onSurfaceVariant,
                )
              : Text(
                  String.fromCharCodes(
                    code.codeUnits.map((unit) => 0x1F1E6 + unit - 65),
                  ),
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: size, height: 1),
                ),
        ),
      ),
    );
  }
}
