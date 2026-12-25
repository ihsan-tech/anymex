import 'package:anymex/constants/app_look.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:flutter/material.dart';

/// Flat card with a name, a small line under it and a picture that fades in
/// on the right.
class ImageButton extends StatelessWidget {
  final String buttonText;
  final String? subText;
  final IconData? tagIcon;
  final VoidCallback onPressed;
  final VoidCallback? onLongPress;
  final String backgroundImage;
  final Color? backgroundColor;
  final double width;
  final double height;
  final double borderRadius;
  final TextStyle? textStyle;
  final double margin;
  final double imageProportion;

  const ImageButton({
    super.key,
    required this.buttonText,
    this.subText,
    this.tagIcon,
    required this.onPressed,
    this.backgroundColor,
    this.onLongPress,
    required this.backgroundImage,
    this.width = 160,
    this.height = 60,
    this.borderRadius = 18,
    this.textStyle,
    this.margin = 0,
    this.imageProportion = 0.4,
  });

  /// "ANIME LIST" reads as "Anime list".
  static String nameOf(String text) {
    final clean = text.trim();
    if (clean.length < 2 || clean != clean.toUpperCase()) return clean;
    return clean[0] + clean.substring(1).toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final card = backgroundColor ?? context.lookCard;
    final sub = subText ?? '';
    final name = nameOf(buttonText);

    return Semantics(
      button: true,
      label: sub.isEmpty ? name : '$name, $sub',
      excludeSemantics: true,
      child: Container(
        width: width,
        height: height,
        margin: EdgeInsets.symmetric(vertical: margin),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(10),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final picture = width * 0.42;
            return GestureDetector(
              onTap: onPressed,
              onLongPress: onLongPress,
              behavior: HitTestBehavior.opaque,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (backgroundImage.isNotEmpty)
                    Positioned(
                      top: 0,
                      bottom: 0,
                      right: 0,
                      width: picture,
                      child: AnymeXImage(
                        imageUrl: backgroundImage,
                        fit: BoxFit.cover,
                        width: picture,
                        height: double.infinity,
                        radius: 0,
                      ),
                    ),
                  Positioned(
                    top: 0,
                    bottom: 0,
                    right: 0,
                    // One pixel wider, so no picture edge shows on the left.
                    width: picture + 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            card,
                            card.withValues(alpha: 0.55),
                            card.withValues(alpha: 0.15),
                          ],
                          stops: const [0, 0.55, 1],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    top: 0,
                    bottom: 0,
                    right: width * 0.24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnymeXText.semiBold(
                          name,
                          size: 15,
                          maxLines: 1,
                          color: colors.onSurface,
                        ),
                        if (sub.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          AnymeXText(
                            sub,
                            size: 11,
                            maxLines: 1,
                            color: context.lookMuted,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
