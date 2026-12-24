import 'package:material_ui/material_ui.dart';

import '../formatters.dart';
import '../theme.dart';

class VndPriceText extends StatelessWidget {
  const VndPriceText(
    this.amountVnd, {
    super.key,
    this.style,
    this.prefix = '',
  });

  final int amountVnd;
  final TextStyle? style;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyMedium;
    return Text(
      '$prefix${formatVnd(amountVnd)}',
      style: base?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class FoodArtBanner extends StatelessWidget {
  const FoodArtBanner({
    super.key,
    required this.accentColorValue,
    required this.emoji,
    required this.category,
    this.height = 112,
    this.badgeText,
  });

  final int accentColorValue;
  final String emoji;
  final String category;
  final double height;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final baseColor = Color(accentColorValue);
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            baseColor.withValues(alpha: 0.92),
            Color.lerp(baseColor, Colors.black, 0.35)!,
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            bottom: -10,
            child: ExcludeSemantics(
              child: Text(
                emoji,
                style: TextStyle(
                  fontSize: height * 0.62,
                  color: Colors.white.withValues(alpha: 0.24),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      category,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  if (badgeText != null) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          badgeText!,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: const Color(0xFF003818),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                emoji,
                style: const TextStyle(fontSize: 34),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AllInPricePill extends StatelessWidget {
  const AllInPricePill({
    super.key,
    required this.allInVnd,
    required this.dishVnd,
    this.hasSurge = false,
  });

  final int allInVnd;
  final int dishVnd;
  final bool hasSurge;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Giá trọn gói giao tận nơi ${formatVnd(allInVnd)}, không phí ẩn',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: hasSurge ? cs.secondaryContainer : cs.primaryContainer,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasSurge ? Icons.thunderstorm_outlined : Icons.verified_outlined,
              size: 15,
              color:
                  hasSurge ? cs.onSecondaryContainer : cs.onPrimaryContainer,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                'Trọn gói từ ${formatVnd(allInVnd)} (món ${formatVnd(dishVnd)} · 0đ phí nền tảng)',
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: hasSurge
                          ? cs.onSecondaryContainer
                          : cs.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 34, color: cs.onPrimaryContainer),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
