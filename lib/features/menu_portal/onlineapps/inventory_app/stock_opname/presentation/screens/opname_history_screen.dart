import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../../core/network/api_exception.dart';
import '../../../../../../../core/theme/app_colors.dart';
import '../../../../../../../core/theme/app_text_styles.dart';
import '../../../../../../../core/widgets/app_error_view.dart';
import '../../../../../../../core/widgets/app_shimmer.dart';
import '../../../presentation/widgets/item_request_empty_state.dart';
import '../../domain/opname_formatters.dart';
import '../../data/inventory_stock_opname_repository.dart';
import '../../domain/opname_record.dart';
import '../widgets/opname_status_badge.dart';
import 'opname_history_detail_screen.dart';
import '../widgets/opname_app_bar.dart';
import '../widgets/opname_card.dart';
import '../widgets/opname_text_styles.dart';
import '../widgets/opname_theme.dart';

/// Opname list: every opname document (drafts and confirmed) with a status
/// filter. Tapping one opens its detail, where a draft can be edited,
/// confirmed or deleted. Loaded page by page; the next page is fetched when
/// the list is scrolled near the end.
class OpnameHistoryScreen extends StatefulWidget {
  const OpnameHistoryScreen({super.key});

  @override
  State<OpnameHistoryScreen> createState() => _OpnameHistoryScreenState();
}

class _OpnameHistoryScreenState extends State<OpnameHistoryScreen> {
  static const _filters = <(String, OpnameStatus?)>[
    ('All', null),
    ('Draft', OpnameStatus.draft),
    ('Confirmed', OpnameStatus.confirmed),
  ];

  final _scroll = ScrollController();
  final _search = TextEditingController();
  Timer? _debounce;

  int _filter = 0;
  List<OpnameSummary> _rows = const [];
  int _page = 0;
  bool _hasMore = false;
  bool _loading = true; // loading the first page
  bool _loadingMore = false;
  String? _error;

  /// Incremented whenever the filter changes or the list is refreshed, so a
  /// late response to an old request does not overwrite the new list.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadFirst();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final nearEnd = _scroll.position.extentAfter < 300;
    if (nearEnd && _hasMore && !_loading && !_loadingMore && _error == null) {
      _loadMore();
    }
  }

  Future<void> _loadFirst() async {
    final gen = ++_generation;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final page = await context
          .read<InventoryStockOpnameRepository>()
          .fetchHistory(
            status: _filters[_filter].$2,
            search: _search.text,
            page: 1,
          );
      if (!mounted || gen != _generation) return;
      setState(() {
        _rows = page.items;
        _page = page.currentPage;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e, st) {
      // Anything that is not an ApiException (missing RepositoryProvider,
      // parsing error, ...) must not leave the spinner running forever.
      debugPrint('Stock opname history failed: $e\n$st');
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = 'Failed to load history: $e';
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final gen = _generation;
    setState(() => _loadingMore = true);
    try {
      final page = await context
          .read<InventoryStockOpnameRepository>()
          .fetchHistory(
            status: _filters[_filter].$2,
            search: _search.text,
            page: _page + 1,
          );
      if (!mounted || gen != _generation) return;
      setState(() {
        _rows = [..._rows, ...page.items];
        _page = page.currentPage;
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } on ApiException catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _setFilter(int i) {
    if (i == _filter) return;
    setState(() {
      _filter = i;
      _rows = const [];
    });
    _loadFirst();
  }

  /// Searches by code or Counted By, once typing pauses.
  void _onSearchChanged(String _) {
    setState(() {}); // shows / hides the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _loadFirst);
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    FocusScope.of(context).unfocus();
    _loadFirst();
  }

  Future<void> _open(OpnameSummary row) async {
    await Navigator.push(
      context,
      opnameRoute(OpnameHistoryDetailScreen(id: row.id, code: row.code)),
    );
    // The status may change in the portal while the detail is open; refresh.
    if (mounted) _loadFirst();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: const OpnameAppBar(title: 'Opname List', showDivider: false),
      body: Column(
        children: [
          _Header(
            search: _search,
            onSearchChanged: _onSearchChanged,
            onClearSearch: _clearSearch,
            labels: [for (final f in _filters) f.$1],
            selectedIndex: _filter,
            onFilterChanged: _setFilter,
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return ShimmerList(
        itemCount: 5,
        spacing: 12,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemBuilder: (context) => const _HistoryCardSkeleton(),
      );
    }
    if (_error != null) {
      return AppErrorView(message: _error!, onRetry: _loadFirst);
    }
    if (_rows.isEmpty) {
      final searching = _search.text.trim().isNotEmpty;
      return RefreshIndicator(
        onRefresh: _loadFirst,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ItemRequestEmptyState(
              title: searching ? 'No matching opname' : 'No stock opname yet',
              message: searching
                  ? 'Nothing matches "${_search.text.trim()}". '
                      'Try another code or name.'
                  : _filter == 0
                      ? 'Opname documents will appear here once they are '
                          'created.'
                      : 'There is no ${_filters[_filter].$1.toLowerCase()} '
                          'opname.',
              actionLabel: searching ? 'Clear search' : null,
              onAction: searching ? _clearSearch : null,
            ),
          ],
        ),
      );
    }

    final entries = _entries();
    return RefreshIndicator(
      onRefresh: _loadFirst,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: entries.length + (_loadingMore ? 1 : 0),
        itemBuilder: (_, i) {
          if (i >= entries.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          return switch (entries[i]) {
            _MonthEntry(:final label) => _MonthHeader(label: label),
            _RowEntry(:final row) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _HistoryCard(row: row, onTap: () => _open(row)),
              ),
          };
        },
      ),
    );
  }

  /// The rows with a month header before each new month (the API returns
  /// them newest first). Rows without a date go under "No date".
  List<_Entry> _entries() {
    final out = <_Entry>[];
    String? current;
    for (final row in _rows) {
      final label = row.date == null ? 'No date' : formatMonthYear(row.date!);
      if (label != current) {
        out.add(_MonthEntry(label));
        current = label;
      }
      out.add(_RowEntry(row));
    }
    return out;
  }
}

/// Search box and status filter, continuing the white app bar.
class _Header extends StatelessWidget {
  final TextEditingController search;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onFilterChanged;

  const _Header({
    required this.search,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.labels,
    required this.selectedIndex,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: TextField(
              controller: search,
              onChanged: onSearchChanged,
              textInputAction: TextInputAction.search,
              style: AppTextStyles.body,
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: AppColors.bg,
                hintText: 'Search code or counted by',
                hintStyle:
                    AppTextStyles.body.copyWith(color: AppColors.textMuted),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: AppColors.textMuted,
                ),
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                        onPressed: onClearSearch,
                      ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.primaryText),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _Segmented(
            labels: labels,
            selectedIndex: selectedIndex,
            onChanged: onFilterChanged,
          ),
        ],
      ),
    );
  }
}

/// Full-width segmented status filter: a soft track with a white "thumb"
/// under the selected option.
class _Segmented extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const _Segmented({
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selectedIndex
                        ? AppColors.card
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: i == selectedIndex
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 6,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    style: AppTextStyles.label.copyWith(
                      fontWeight: i == selectedIndex
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: i == selectedIndex
                          ? AppColors.primaryText
                          : AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

sealed class _Entry {
  const _Entry();
}

class _MonthEntry extends _Entry {
  final String label;
  const _MonthEntry(this.label);
}

class _RowEntry extends _Entry {
  final OpnameSummary row;
  const _RowEntry(this.row);
}

class _MonthHeader extends StatelessWidget {
  final String label;

  const _MonthHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Text(
        label.toUpperCase(),
        style: AppTextStyles.caption.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final OpnameSummary row;
  final VoidCallback onTap;

  const _HistoryCard({required this.row, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final date = row.date == null ? '-' : formatShortDate(row.date!);
    final (accent, accentBg, icon) = switch (row.status) {
      OpnameStatus.draft => (
          AppColors.pending,
          AppColors.pendingBg,
          Icons.edit_note_rounded,
        ),
      OpnameStatus.confirmed => (
          OpnameTextStyles.success,
          AppColors.presentBg,
          Icons.fact_check_outlined,
        ),
      OpnameStatus.other => (
          AppColors.textMuted,
          AppColors.neutralBg,
          Icons.description_outlined,
        ),
    };

    return OpnameCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: status icon, code and date, status badge.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accentBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 21, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.code,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OpnameTextStyles.bodyBold
                            .copyWith(letterSpacing: 0.3),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        date,
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OpnameStatusBadge(status: row.status),
              ],
            ),
          ),
          // Who counted and where.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: _MetaLine(
                    icon: Icons.person_outline_rounded,
                    text: row.countedBy.isEmpty ? '-' : row.countedBy,
                  ),
                ),
                if (row.locationLabel.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetaLine(
                      icon: Icons.storefront_outlined,
                      text: row.locationLabel,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.border),
          // Totals.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            child: Row(
              children: [
                _Stat(value: '${row.itemsCount}', label: 'items'),
                ..._statusStat(),
                const Spacer(),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// What matters about the status: a draft has not touched the stock yet; a
  /// confirmed opname says how many rows were actually adjusted.
  List<Widget> _statusStat() {
    final dot = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Container(
        width: 4,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.border,
          shape: BoxShape.circle,
        ),
      ),
    );
    switch (row.status) {
      case OpnameStatus.draft:
        return [
          dot,
          Flexible(
            child: Text(
              'Stock not changed yet',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.pending,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ];
      case OpnameStatus.confirmed:
        final n = row.adjustedCount;
        if (n == null) return const [];
        return [
          dot,
          if (n == 0)
            Text(
              'No adjustment',
              style: AppTextStyles.caption.copyWith(
                color: OpnameTextStyles.success,
                fontWeight: FontWeight.w600,
              ),
            )
          else
            _Stat(
              value: '$n',
              label: 'adjusted',
              color: OpnameTextStyles.success,
            ),
        ];
      case OpnameStatus.other:
        return const [];
    }
  }
}

/// A bold number followed by a muted label: "159 items".
class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final Color? color;

  const _Stat({required this.value, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: AppTextStyles.body.copyWith(
              fontWeight: FontWeight.w700,
              color: color ?? AppColors.text,
            ),
          ),
          TextSpan(
            text: ' $label',
            style: AppTextStyles.caption.copyWith(
              color: color ?? AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of card info: a small icon and a single-line text.
class _MetaLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MetaLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.label.copyWith(color: AppColors.textMid),
          ),
        ),
      ],
    );
  }
}

/// Loading placeholder shaped like [_HistoryCard].
class _HistoryCardSkeleton extends StatelessWidget {
  const _HistoryCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const ShimmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ShimmerBox(width: 40, height: 40, borderRadius: 12),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerLine(width: 90, height: 13),
                    SizedBox(height: 6),
                    ShimmerLine(width: 70, height: 10),
                  ],
                ),
              ),
              ShimmerBox(width: 72, height: 22, borderRadius: 20),
            ],
          ),
          SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: ShimmerLine(height: 11)),
              SizedBox(width: 24),
              Expanded(child: ShimmerLine(height: 11)),
            ],
          ),
          SizedBox(height: 16),
          ShimmerLine(width: 150, height: 12),
        ],
      ),
    );
  }
}
