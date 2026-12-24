import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Мягкие строки-скелетоны на время первой загрузки списка серверов.
///
/// Вместо резкого спиннера показываем те же пропорции, что у настоящих строк
/// (флаг, название, подпись, хвостовая подпись), с одним плавным бликом слева
/// направо. Анимация конечная — после прохода блик замирает, поэтому не
/// крутится бесконечно и не мешает тестам/батарее.
class ServerListSkeleton extends StatefulWidget {
  /// Создаёт скелетон из [rows] строк.
  const ServerListSkeleton({super.key, this.rows = 4});

  /// Число строк-заглушек.
  final int rows;

  @override
  State<ServerListSkeleton> createState() => _ServerListSkeletonState();
}

class _ServerListSkeletonState extends State<ServerListSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: AppMotion.shimmer,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      _shimmer.value = 1;
    } else {
      _shimmer.forward();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final divider = Divider(
      height: 1,
      indent: 58,
      color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
    );
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var i = 0; i < widget.rows; i++)
            AppStaggeredReveal(
              index: i,
              offset: const Offset(0, 0.06),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SkeletonRow(shimmer: _shimmer, rowIndex: i),
                  if (i < widget.rows - 1) divider,
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow({required this.shimmer, required this.rowIndex});

  final Animation<double> shimmer;
  final int rowIndex;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.onSurface.withValues(alpha: 0.055);
    final highlight = scheme.onSurface.withValues(alpha: 0.12);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;

    return AnimatedBuilder(
      animation: shimmer,
      builder: (context, _) {
        final t = reduceMotion ? 0.5 : shimmer.value;
        final center = -0.25 + 1.5 * t;

        Color barColor(double phase) {
          if (reduceMotion) return base;
          final distance = (phase - center).abs();
          final wave = (1 - distance / 0.38).clamp(0.0, 1.0);
          return Color.lerp(base, highlight, wave)!;
        }

        Widget bar({
          required double phase,
          required double height,
          double? width,
          double widthFactor = 1,
        }) {
          final box = Container(
            height: height,
            width: width,
            decoration: BoxDecoration(
              color: barColor(phase),
              borderRadius: BorderRadius.circular(height / 2),
            ),
          );
          if (width != null) return box;
          return FractionallySizedBox(widthFactor: widthFactor, child: box);
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: barColor(0.08 + rowIndex * 0.01),
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    bar(
                      widthFactor: rowIndex.isEven ? 0.58 : 0.46,
                      height: 13,
                      phase: 0.28,
                    ),
                    const SizedBox(height: 7),
                    bar(
                      widthFactor: rowIndex.isEven ? 0.32 : 0.40,
                      height: 9,
                      phase: 0.42,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              bar(height: 11, phase: 0.82, width: 46),
            ],
          ),
        );
      },
    );
  }
}
