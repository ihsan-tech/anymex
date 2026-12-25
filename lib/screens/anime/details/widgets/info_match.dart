import 'dart:async';

import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/info/info_finder.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/screens/anime/details/controller/media_details_controller.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_bottomsheet.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Says where the info of an extension title comes from and lets the person
/// pick another title when it is the wrong one.
class InfoMatchCard extends StatelessWidget {
  final MediaDetailsController controller;

  const InfoMatchCard({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final match = controller.infoMatch.value;
      final loading = controller.isInfoLoading.value;
      final name = match == null
          ? ''
          : InfoFinder.isKnown(match.englishTitle)
              ? match.englishTitle!
              : match.title;

      return Container(
        padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
        decoration: BoxDecoration(
          color: context.lookCard,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: AnymeXText(
                loading
                    ? 'Looking for more info…'
                    : match == null
                        ? 'No extra info found for this name'
                        : 'Info from AniList: $name',
                size: 13,
                maxLines: 2,
                color: context.lookMuted,
              ),
            ),
            const SizedBox(width: 8),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(13),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              LookTextAction(
                label: match == null ? 'Find it' : 'Wrong one?',
                onTap: () => showInfoMatchSheet(context, controller),
              ),
          ],
        ),
      );
    });
  }
}

Future<void> showInfoMatchSheet(
  BuildContext context,
  MediaDetailsController controller,
) {
  return AnymeXSheet(
    showDragHandle: true,
    customWidget: _InfoMatchPicker(controller: controller),
  ).show<void>(context);
}

class _InfoMatchPicker extends StatefulWidget {
  final MediaDetailsController controller;

  const _InfoMatchPicker({required this.controller});

  @override
  State<_InfoMatchPicker> createState() => _InfoMatchPickerState();
}

class _InfoMatchPickerState extends State<_InfoMatchPicker> {
  late final TextEditingController _name = TextEditingController(
      text: InfoFinder.clean(widget.controller.media.value.title));
  Timer? _wait;
  List<Media>? _results;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _wait?.cancel();
    _name.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final request = ++_request;
    final query = _name.text.trim();
    if (query.isEmpty) return;
    setState(() => _results = null);
    final media = widget.controller.media.value;
    final results = await InfoFinder.search(query, media.mediaType,
        adult: media.isAdult == true);
    if (mounted && request == _request) setState(() => _results = results);
  }

  void _choose(Media? choice) {
    Navigator.of(context).pop();
    widget.controller.chooseInfoMatch(choice);
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    final colors = Theme.of(context).colorScheme;
    final current = widget.controller.infoMatch.value?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LookPanelHeader(
          title: 'Choose the right title',
          onClose: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          onChanged: (_) {
            _wait?.cancel();
            _wait = Timer(const Duration(milliseconds: 600), _search);
          },
          style: const TextStyle(fontSize: 16),
          decoration: InputDecoration(
            hintText: 'Name',
            prefixIcon: const Icon(Icons.search_rounded, size: 22),
            filled: true,
            fillColor: colors.onSurface.withValues(alpha: 0.08),
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.42,
          child: results == null
              ? const Center(child: CircularProgressIndicator())
              : results.isEmpty
                  ? Center(
                      child: AnymeXText(
                        'Nothing found. Try a shorter or other name.',
                        size: 14,
                        textAlign: TextAlign.center,
                        color: context.lookMuted,
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.zero,
                      itemCount: results.length,
                      itemBuilder: (context, index) =>
                          _row(context, results[index], current),
                    ),
        ),
        const SizedBox(height: 4),
        Center(
          child: LookTextAction(
            label: "Show only the extension's info",
            onTap: () => _choose(null),
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, Media item, String? current) {
    final other = item.romajiTitle != item.title &&
            InfoFinder.isKnown(item.romajiTitle)
        ? item.romajiTitle
        : '';
    return Semantics(
      button: true,
      selected: item.id == current,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _choose(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              AnymeXImage(
                imageUrl: item.poster,
                width: 46,
                height: 66,
                radius: 8,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnymeXText.semiBold(item.title, size: 15, maxLines: 2),
                    if (other.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      AnymeXText(other,
                          size: 13, maxLines: 1, color: context.lookMuted),
                    ],
                  ],
                ),
              ),
              if (item.id == current)
                Icon(Icons.check_rounded,
                    size: 22,
                    color: Theme.of(context).colorScheme.secondary),
            ],
          ),
        ),
      ),
    );
  }
}
