import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/search/widgets/search_filter_kit.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:get/get.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/anymex_pills.dart';
import 'package:anymex_extension_runtime_bridge/Services/Mangayomi/Eval/dart/model/filter.dart';
import 'package:flutter/material.dart';

class ExtensionFilterSheet extends StatefulWidget {
  final List<dynamic> filterList;
  final List<dynamic> activeFilters;
  final void Function(List<dynamic> applied) onApply;
  final Future<List<dynamic>> Function() onReset;
  final VoidCallback? onClose;
  final bool isInSheet;

  const ExtensionFilterSheet({
    super.key,
    required this.filterList,
    required this.activeFilters,
    required this.onApply,
    required this.onReset,
    this.onClose,
    this.isInSheet = false,
  });

  @override
  State<ExtensionFilterSheet> createState() => ExtensionFilterSheetState();
}

class ExtensionFilterSheetState extends State<ExtensionFilterSheet> {
  late List<dynamic> _filters;
  bool _isResetting = false;
  final Map<int, String> _groupQueries = {};

  @override
  void initState() {
    super.initState();
    _filters = _deepCloneFilters(widget.filterList, widget.activeFilters);
  }

  @override
  void didUpdateWidget(covariant ExtensionFilterSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterList != widget.filterList ||
        oldWidget.activeFilters != widget.activeFilters) {
      _filters = _deepCloneFilters(widget.filterList, widget.activeFilters);
    }
  }

  List<dynamic> _deepCloneFilters(
    List<dynamic> source,
    List<dynamic> active,
  ) {
    if (active.isEmpty) return List.from(source);

    final activeMap = <String, dynamic>{};
    for (final f in active) {
      final key = _filterKey(f);
      if (key != null) activeMap[key] = f;
    }
    return source.map((f) {
      final key = _filterKey(f);
      if (key != null && activeMap.containsKey(key)) return activeMap[key];
      return f;
    }).toList();
  }

  String? _filterKey(dynamic f) {
    if (f is CheckBoxFilter) return 'cb|${f.name}|${f.value}';
    if (f is SelectFilter) return 'sel|${f.name}';
    if (f is TriStateFilter) return 'tri|${f.name}|${f.value}';
    if (f is SortFilter) return 'sort|${f.name}';
    if (f is TextFilter) return 'txt|${f.name}';
    if (f is GroupFilter) return 'grp|${f.name}';
    return null;
  }

  int _activeCount() {
    int count = 0;
    for (final f in _filters) {
      if (f is CheckBoxFilter && f.state == true) count++;
      if (f is TriStateFilter && f.state != 0) count++;
      if (f is SelectFilter && f.state != 0) count++;
      if (f is TextFilter && f.state.isNotEmpty) count++;
      if (f is GroupFilter) {
        for (final inner in f.state) {
          if (inner is CheckBoxFilter && inner.state == true) count++;
          if (inner is TriStateFilter && inner.state != 0) count++;
        }
      }
    }
    return count;
  }

  void _apply() {
    final applied = _filters.where((f) {
      if (f is CheckBoxFilter) return f.state == true;
      if (f is TriStateFilter) return f.state != 0;
      if (f is SelectFilter) return f.state != 0;
      if (f is SortFilter) return true;
      if (f is TextFilter) return f.state.isNotEmpty;
      if (f is GroupFilter) {
        return f.state.any((inner) {
          if (inner is CheckBoxFilter) return inner.state == true;
          if (inner is TriStateFilter) return inner.state != 0;
          if (inner is GroupFilter) return true;
          return false;
        });
      }
      return false;
    }).toList();
    widget.onApply(applied.isEmpty ? [] : _filters);
    (widget.onClose ?? () => Navigator.pop(context))();
  }

  Future<void> _reset() async {
    if (_isResetting) return;
    setState(() => _isResetting = true);
    try {
      final freshFilters = await widget.onReset();
      if (mounted) {
        setState(() {
          _filters = freshFilters;
          _groupQueries.clear();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _filters = List.from(widget.filterList));
      }
    } finally {
      if (mounted) setState(() => _isResetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FilterPanel(
      isInSheet: widget.isInSheet,
      isResetting: _isResetting,
      activeCount: _activeCount(),
      onReset: _reset,
      onApply: _apply,
      onClose: widget.onClose ?? () => Navigator.pop(context),
      children: [
        for (int i = 0; i < _filters.length; i++) _buildFilter(i),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
          child: AnymeXText(
            context.l10n.extensionResetFiltersNote,
            size: 13,
            maxLines: 5,
            color: context.lookMuted,
          ),
        ),
      ],
    );
  }

  static String? _chosenIn(SelectFilter f) {
    if (f.state < 0 || f.state >= f.values.length) return null;
    final option = f.values[f.state];
    return option is SelectFilterOption ? option.name : null;
  }

  Widget _buildFilter(int index) {
    final f = _filters[index];
    if (f is HeaderFilter) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
        child: AnymeXText.semiBold(f.name, size: 15.5, maxLines: 3),
      );
    }
    if (f is SeparatorFilter) return const SizedBox(height: 8);
    if (f is CheckBoxFilter) return _buildCheckbox(index, f);
    if (f is TriStateFilter) return _buildTriState(index, f);
    if (f is SelectFilter) return _buildSelect(index, f);
    if (f is SortFilter) return _buildSort(index, f);
    if (f is TextFilter) return _buildText(index, f);
    if (f is GroupFilter) return _buildGroup(index, f);
    return const SizedBox.shrink();
  }

  Widget _buildCheckbox(int i, CheckBoxFilter f) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnymeXPills(
        style: PillStyle.expressive,
        wrap: true,
        items: [
          PillItem(
            label: f.name,
            icon: f.state ? Icons.check_rounded : null,
            isSelected: f.state,
            onTap: () => setState(() {
              _filters[i] = CheckBoxFilter(
                f.type,
                f.name,
                f.value,
                f.typeName,
                state: !f.state,
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildTriState(int i, TriStateFilter f) {
    final labels = [
      context.l10n.labelOff,
      context.l10n.includeLabel,
      context.l10n.excludeLabel,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnymeXPills(
        style: PillStyle.expressive,
        wrap: true,
        items: [
          PillItem(
            label: '${f.name}: ${labels[f.state]}',
            icon: f.state == 1
                ? Icons.check_rounded
                : (f.state == 2 ? Icons.close_rounded : null),
            isSelected: f.state != 0,
            onTap: () => setState(() {
              _filters[i] = TriStateFilter(
                f.type,
                f.name,
                f.value,
                f.typeName,
                state: (f.state + 1) % 3,
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildSelect(int i, SelectFilter f) {
    final options = <PillItem>[];
    for (int j = 0; j < f.values.length; j++) {
      final opt = f.values[j];
      if (opt is! SelectFilterOption) continue;
      options.add(
        PillItem(
          label: opt.name,
          isSelected: f.state == j,
          onTap: () => setState(() {
            _filters[i] = SelectFilter(
              f.type,
              f.name,
              j,
              f.values,
              f.typeName,
            );
          }),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LookGroup(
        margin: EdgeInsets.zero,
        children: [
          LookExpandRow(
            title: f.name,
            value: _chosenIn(f),
            child: AnymeXPills(
              style: PillStyle.expressive,
              wrap: true,
              scrollPadding: EdgeInsets.zero,
              items: options,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSort(int i, SortFilter f) {
    final state = f.state;
    final options = <PillItem>[];
    for (int j = 0; j < f.values.length; j++) {
      final opt = f.values[j];
      if (opt is! SelectFilterOption) continue;
      final selected = state.index == j;
      options.add(
        PillItem(
          label: opt.name,
          icon: selected
              ? (state.ascending
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded)
              : null,
          isSelected: selected,
          onTap: () => setState(() {
            final newAsc = selected ? !state.ascending : true;
            _filters[i] = SortFilter(
              f.type,
              f.name,
              SortState(j, newAsc, state.typeName),
              f.values,
              f.typeName,
            );
          }),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LookGroup(
        margin: EdgeInsets.zero,
        children: [
          LookExpandRow(
            title: f.name,
            value: options.firstWhereOrNull((o) => o.isSelected)?.label,
            child: AnymeXPills(
              style: PillStyle.expressive,
              wrap: true,
              scrollPadding: EdgeInsets.zero,
              items: options,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildText(int i, TextFilter f) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        initialValue: f.state,
        decoration: filterFieldDecoration(context, label: f.name),
        onChanged: (v) {
          _filters[i] = TextFilter(f.type, f.name, f.typeName, state: v);
        },
      ),
    );
  }

  Widget _buildGroup(int idx, GroupFilter group) {
    final query = (_groupQueries[idx] ?? '').toLowerCase();
    final flatItems = group.state.where((item) {
      if (item is! CheckBoxFilter && item is! TriStateFilter) return false;
      if (query.isEmpty) return true;
      final name =
          (item is CheckBoxFilter ? item.name : (item as TriStateFilter).name)
              .toLowerCase();
      return name.contains(query);
    }).toList();

    final subGroups = group.state.whereType<GroupFilter>().where((sg) {
      if (query.isEmpty) return true;
      if (sg.name.toLowerCase().contains(query)) return true;
      return sg.state.any((item) {
        final name = (item is CheckBoxFilter
                ? item.name
                : (item is TriStateFilter ? item.name : ''))
            .toLowerCase();
        return name.contains(query);
      });
    }).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LookGroup(
        margin: EdgeInsets.zero,
        children: [
          LookExpandRow(
        title: group.name,
        value: _chosenInGroup(group),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            TextField(
              onChanged: (val) =>
                  setState(() => _groupQueries[idx] = val.trim()),
              decoration: filterFieldDecoration(context,
                  hint: context.l10n.search2(group.name.toLowerCase()),
                  search: true),
            ),
            const SizedBox(height: 10),
            if (flatItems.isEmpty && subGroups.isEmpty)
              AnymeXText.regular(
                context.l10n.noMatchesFound,
                size: 12,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .opaque(0.5, iReallyMeanIt: true),
              ),
            if (flatItems.isNotEmpty) _buildGroupItemPills(flatItems),
            for (final sg in subGroups) ...[
              const SizedBox(height: 8),
              _buildSubGroup(sg, query),
            ],
          ],
        ),
          ),
        ],
      ),
    );
  }

  static String? _chosenInGroup(GroupFilter group) {
    var count = 0;
    void add(List<dynamic> items) {
      for (final item in items) {
        if (item is CheckBoxFilter && item.state) count++;
        if (item is TriStateFilter && item.state != 0) count++;
        if (item is GroupFilter) add(item.state);
      }
    }

    add(group.state);
    return count == 0 ? null : '$count chosen';
  }

  Widget _buildSubGroup(GroupFilter subGroup, String query) {
    final subItems = subGroup.state.where((item) {
      if (query.isEmpty) return true;
      final name = (item is CheckBoxFilter
              ? item.name
              : (item is TriStateFilter ? item.name : ''))
          .toLowerCase();
      return name.contains(query);
    }).toList();

    if (subItems.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LookGroupTitle(subGroup.name),
        _buildGroupItemPills(subItems),
      ],
    );
  }

  Widget _buildGroupItemPills(List<dynamic> items) {
    return AnymeXPills(
      style: PillStyle.expressive,
      wrap: true,
      items: items.map((item) {
        if (item is CheckBoxFilter) {
          return PillItem(
            label: item.name,
            isSelected: item.state,
            onTap: () => setState(() => item.state = !item.state),
          );
        }
        final tri = item as TriStateFilter;
        return PillItem(
          label: tri.name,
          icon: tri.state == 1
              ? Icons.check_rounded
              : (tri.state == 2 ? Icons.close_rounded : null),
          isSelected: tri.state != 0,
          onTap: () => setState(() => tri.state = (tri.state + 1) % 3),
        );
      }).toList(),
    );
  }
}
