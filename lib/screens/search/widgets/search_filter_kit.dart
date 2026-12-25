import 'package:anymex/widgets/common/look_panel.dart';
import 'package:flutter/material.dart';

bool isFilterDesktop(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 650;

class FilterSidePane extends StatelessWidget {
  final bool isOpen;
  final VoidCallback onClose;
  final Widget child;

  const FilterSidePane({
    super.key,
    required this.isOpen,
    required this.onClose,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final paneWidth = (size.width * 0.36).clamp(340.0, 440.0);
    final topInset = MediaQuery.paddingOf(context).top + 12;
    final bottomInset = MediaQuery.paddingOf(context).bottom + 14;

    return IgnorePointer(
      ignoring: !isOpen,
      child: Stack(
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
            opacity: isOpen ? 1.0 : 0.0,
            child: GestureDetector(
              onTap: onClose,
              behavior: HitTestBehavior.opaque,
              child: Container(
                color: Colors.black.withValues(alpha: 0.36),
              ),
            ),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            top: topInset,
            bottom: bottomInset,
            right: isOpen ? 14 : -(paneWidth + 28),
            width: paneWidth,
            child: LookGlass(
              borderRadius: BorderRadius.circular(30),
              opacity: 0.86,
              child: LookPanelTheme(child: child),
            ),
          ),
        ],
      ),
    );
  }
}

/// The page inside every filter panel: name, Reset, close, the choices and
/// one button at the bottom.
class FilterPanel extends StatelessWidget {
  final List<Widget> children;
  final bool isLoading;
  final bool isResetting;
  final bool isInSheet;
  final int activeCount;
  final VoidCallback onReset;
  final VoidCallback onApply;
  final VoidCallback? onClose;

  const FilterPanel({
    super.key,
    required this.children,
    required this.onReset,
    required this.onApply,
    required this.onClose,
    this.isLoading = false,
    this.isResetting = false,
    this.isInSheet = false,
    this.activeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final side = isInSheet ? 0.0 : 14.0;
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(side + 4, isInSheet ? 0 : 10, side, 6),
          child: LookPanelHeader(
            title: 'Filters',
            size: isInSheet ? 23 : 20,
            onClose: onClose,
            actions: [
              if (isResetting)
                const Padding(
                  padding: EdgeInsets.all(13),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (activeCount > 0)
                LookTextAction(label: 'Reset', onTap: onReset),
            ],
          ),
        ),
        Expanded(
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(side, 6, side, 16),
                  children: children,
                ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(side, 8, side, isInSheet ? 0 : 14),
          child: LookMainButton(
            label: activeCount > 0
                ? 'Show results ($activeCount)'
                : 'Show results',
            onTap: onApply,
          ),
        ),
      ],
    );
  }
}

/// A heading with its chips below.
Widget buildFilterSectionCard(
  BuildContext context, {
  required String title,
  Widget? trailing,
  required Widget child,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LookGroupTitle(title, trailing: trailing),
        child,
      ],
    ),
  );
}

InputDecoration filterFieldDecoration(BuildContext context,
    {String? hint, String? label, bool search = false}) {
  return InputDecoration(
    hintText: hint,
    labelText: label,
    prefixIcon:
        search ? const Icon(Icons.search_rounded, size: 21) : null,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    filled: true,
    fillColor:
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.09),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
  );
}
