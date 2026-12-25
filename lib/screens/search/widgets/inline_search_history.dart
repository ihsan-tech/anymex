import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/database/data_keys/keys.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

class InlineSearchHistory extends StatelessWidget {
  final RxList<String> searchTerms;
  final Function(String) onTermSelected;
  final ValueChanged<String>? onTermFill;
  final Function(List<String>) onHistoryUpdated;
  final bool isManga;
  final ServicesType? serviceType;

  const InlineSearchHistory({
    super.key,
    required this.searchTerms,
    required this.onTermSelected,
    this.onTermFill,
    required this.onHistoryUpdated,
    this.isManga = false,
    this.serviceType,
  });

  void _deleteTerm(String term) {
    final updatedTerms = List<String>.from(searchTerms)..remove(term);
    _saveToDatabase(updatedTerms);
    onHistoryUpdated(updatedTerms);
  }

  void _clearAllHistory() {
    _saveToDatabase([]);
    onHistoryUpdated([]);
  }

  void _saveToDatabase(List<String> terms) {
    if (Get.isRegistered<Settings>() &&
        Get.find<Settings>().isIncognito.value) {
      return;
    }
    DynamicKeys.searchHistory.set(
      '${isManga ? 'manga' : 'anime'}_${(serviceType ?? serviceHandler.serviceType.value).name}',
      terms,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (searchTerms.isEmpty) {
      return const SizedBox.shrink();
    }

    final colors = Theme.of(context).colorScheme;
    final displayedTerms = searchTerms.reversed.toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            AnymeXText.semiBold(
              context.l10n.recentSearches,
              size: 16,
              color: colors.onSurface,
            ),
            GestureDetector(
              onTap: _clearAllHistory,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: AnymeXText('Clear all',
                    size: 13, color: context.lookMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (int i = 0; i < displayedTerms.length; i++) ...[
          _buildHistoryTile(
            context,
            term: displayedTerms[i],
            isFirst: i == 0,
            isLast: i == displayedTerms.length - 1,
          ),
          if (i < displayedTerms.length - 1)
            Divider(height: 1, color: context.lookLine),
        ],
      ],
    );
  }

  Widget _buildHistoryTile(
    BuildContext context, {
    required String term,
    required bool isFirst,
    required bool isLast,
  }) {
    return AnymeXTile(
      style: TileStyle.classic,
      padding: const EdgeInsets.symmetric(vertical: 8),
      icon: Iconsax.clock,
      title: term,
      maxLines: 1,
      showChevron: false,
      onTap: () => onTermSelected(term),
      onLongPress: () => _deleteTerm(term),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _action(context, Icons.south_west_rounded, 
              () => (onTermFill ?? onTermSelected)(term)),
          _action(context, Icons.close_rounded, () => _deleteTerm(term)),
        ],
      ),
    );
  }

  Widget _action(BuildContext context, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Icon(icon,
            size: 18, color: Theme.of(context).colorScheme.onSurface),
      ),
    );
  }
}
