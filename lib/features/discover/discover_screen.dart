import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/zenkai_theme.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common.dart';
import '../../state/providers.dart';
import '../../state/ui_state.dart';

const _genres = ['Action', 'Sci-Fi', 'Drama', 'Slice of Life', 'Mystery', 'Fantasy', 'Mecha', 'Romance', 'Thriller'];
const _modes = ['All', 'Trending', 'Popular', 'This Season'];
const _sorts = ['Popularity', 'Score', 'Newest', 'Title'];
const _years = ['2026', '2025', '2024', '2023'];
const _formats = {'TV': 'TV', 'MOVIE': 'Movie', 'OVA': 'OVA', 'ONA': 'ONA'};
const _statuses = {'RELEASING': 'Airing', 'FINISHED': 'Finished', 'NOT_YET_RELEASED': 'Upcoming'};

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(discoverProvider).query);
    ref.listenManual<int>(searchFocusTickProvider, (prev, next) {
      if (mounted) {
        _focusNode.requestFocus();
        _controller.selection = TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _syncController(String value) {
    if (_controller.text == value) return;
    _syncing = true;
    _controller.text = value;
    _controller.selection = TextSelection.collapsed(offset: value.length);
    _syncing = false;
  }

  @override
  Widget build(BuildContext context) {
    final compact = isCompact(context);
    final state = ref.watch(discoverProvider);
    final notifier = ref.read(discoverProvider.notifier);
    _syncController(state.query);

    if (compact) return _buildMobile(context, state, notifier);

    final showingGenreExplore = state.query.trim().isEmpty && state.genres.isEmpty && state.mode == 'All';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DiscoverHeader(
          controller: _controller,
          focusNode: _focusNode,
          state: state,
          syncing: _syncing,
          onChanged: notifier.setQuery,
          onSubmitted: (_) => notifier.submitQueryNow(),
          onClear: () {
            _controller.clear();
            notifier.setQuery('');
            notifier.submitQueryNow();
          },
          onMode: notifier.setMode,
          onSort: notifier.setSort,
          onToggleGenre: notifier.toggleGenre,
          onYear: notifier.setYear,
          onFormat: notifier.setFormat,
          onStatus: notifier.setStatus,
          onReset: () {
            _controller.clear();
            notifier.reset();
            _focusNode.unfocus();
          },
        ),
        const SizedBox(height: 20),
        if (state.fromCache) const _CacheStrip(),
        if (showingGenreExplore && !state.loading) ...[
          _GenreExplore(compact: false, onPick: (g) => notifier.toggleGenre(g)),
          const SizedBox(height: 22),
        ],
        _buildResults(context, state, notifier, compact: false),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // Mobile
  // -------------------------------------------------------------------------

  Widget _buildMobile(BuildContext context, DiscoverState state, DiscoverNotifier notifier) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: ZenkaiSearchField(
                  controller: _controller,
                  focusNode: _focusNode,
                  hint: 'Search anime...',
                  height: 44,
                  onChanged: notifier.setQuery,
                  onSubmitted: (_) => notifier.submitQueryNow(),
                ),
              ),
              const SizedBox(width: 8),
              _FilterButton(
                count: state.filterCount,
                active: state.filterCount > 0,
                onTap: () => _openFilterSheet(context, state, notifier),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _QuickChip(label: 'Trending', selected: state.mode == 'Trending', onTap: () => notifier.setMode(state.mode == 'Trending' ? 'All' : 'Trending')),
              _QuickChip(label: 'Popular', selected: state.mode == 'Popular', onTap: () => notifier.setMode(state.mode == 'Popular' ? 'All' : 'Popular')),
              _QuickChip(label: 'Seasonal', selected: state.mode == 'This Season', onTap: () => notifier.setMode(state.mode == 'This Season' ? 'All' : 'This Season')),
              for (final g in ['Action', 'Sci-Fi', 'Drama', 'Fantasy', 'Mystery', 'Slice of Life'])
                _QuickChip(label: g, selected: state.genres.contains(g), onTap: () => notifier.toggleGenre(g)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (state.fromCache) const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _CacheStrip()),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: _buildResults(context, state, notifier, compact: true),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Future<void> _openFilterSheet(BuildContext context, DiscoverState state, DiscoverNotifier notifier) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ZenkaiColors.surfaceModal,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => _FilterSheet(state: state, notifier: notifier),
    );
  }

  // -------------------------------------------------------------------------
  // Results
  // -------------------------------------------------------------------------

  Widget _buildResults(BuildContext context, DiscoverState state, DiscoverNotifier notifier, {required bool compact}) {
    if (state.loading && state.results.isEmpty) {
      return ResponsivePosterGrid(
        children: List.generate(compact ? 9 : 10, (_) => const PosterSkeleton(width: double.infinity)),
      );
    }
    if (state.error != null && state.results.isEmpty) {
      return ZenkaiStatePanel(
        title: 'Failed to reach AniList metadata',
        description: state.error!,
        isError: true,
        icon: Icons.cloud_off_outlined,
        actions: [
          ZenkaiButton(
            label: 'Retry Request',
            variant: ZenkaiButtonVariant.accent,
            onPressed: () => notifier.search(),
          ),
          ZenkaiButton(label: 'Check Backend Settings', onPressed: () => context.go('/settings')),
        ],
      );
    }
    if (state.results.isEmpty) {
      return ZenkaiStatePanel(
        title: 'No anime found',
        description: state.query.trim().isNotEmpty
            ? 'No results matched "${state.query.trim()}" with the active filters. Try removing genre filters or checking an alternate Romaji spelling.'
            : 'Try adjusting your active genre, year, or season filters.',
        icon: Icons.search_off_rounded,
        actions: [
          ZenkaiButton(
            label: 'Clear Filters',
            onPressed: () {
              _controller.clear();
              notifier.reset();
            },
          ),
        ],
      );
    }

    final activeLabels = <String>[
      ...state.genres,
      if (state.mode != 'All') state.mode,
      if (state.yearRange != null) state.yearRange!,
      if (state.format != null) _formats[state.format] ?? state.format!,
      if (state.status != null) _statuses[state.status] ?? state.status!,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 0, vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textSecondary),
                    children: [
                      const TextSpan(text: 'Showing '),
                      TextSpan(
                        text: '${state.results.length}',
                        style: const TextStyle(color: ZenkaiColors.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: state.hasMore ? '+ titles' : ' titles'),
                      if (activeLabels.isNotEmpty)
                        TextSpan(text: ' • Filtered by ${activeLabels.join(', ')}'),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!compact)
                const Text(
                  'AniList Metadata • AniBridge Ready',
                  style: TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.textTertiary),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ResponsivePosterGrid(
          children: [
            for (final a in state.results)
              PosterCard(
                anime: a,
                compact: compact,
                showProgress: true,
                onTap: () => context.go('/anime/${a.id}'),
                onPlay: compact ? null : () => context.go('/watch/${a.id}/1'),
              ),
          ],
        ),
        if (state.loadingMore) ...[
          const SizedBox(height: 24),
          const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: ZenkaiColors.accentPrimary))),
        ] else if (state.hasMore) ...[
          const SizedBox(height: 24),
          Center(
            child: ZenkaiButton(
              label: 'Load more titles',
              onPressed: () => notifier.search(loadMore: true),
            ),
          ),
        ],
        if (state.error != null && state.results.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(state.error!, style: const TextStyle(color: ZenkaiColors.error, fontSize: 13)),
        ],
      ],
    );
  }
}

class _CacheStrip extends StatelessWidget {
  const _CacheStrip();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: ZenkaiColors.errorBg,
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        border: Border.all(color: const Color(0x59E55353)),
      ),
      child: const Text(
        'Offline — showing cached results',
        style: TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textPrimary),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Desktop header controls
// ---------------------------------------------------------------------------

class _DiscoverHeader extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final DiscoverState state;
  final bool syncing;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final ValueChanged<String> onMode;
  final ValueChanged<String> onSort;
  final ValueChanged<String> onToggleGenre;
  final ValueChanged<String?> onYear;
  final ValueChanged<String?> onFormat;
  final ValueChanged<String?> onStatus;
  final VoidCallback onReset;

  const _DiscoverHeader({
    required this.controller,
    required this.focusNode,
    required this.state,
    required this.syncing,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
    required this.onMode,
    required this.onSort,
    required this.onToggleGenre,
    required this.onYear,
    required this.onFormat,
    required this.onStatus,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480, minWidth: 260),
              child: LayoutBuilder(
                builder: (context, c) => SizedBox(
                  width: c.maxWidth,
                  child: ZenkaiSearchField(
                    controller: controller,
                    focusNode: focusNode,
                    hint: 'Search anime by title, studio, or genre...',
                    showShortcut: true,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    onClear: onClear,
                  ),
                ),
              ),
            ),
            _Segmented(values: _modes, selected: state.mode, onSelect: onMode),
            _SelectBox(
              label: 'Sort',
              value: state.sort,
              width: 150,
              onChanged: onSort,
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final g in _genres)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ZenkaiChip(
                    label: g,
                    selected: state.genres.contains(g),
                    onTap: () => onToggleGenre(g),
                  ),
                ),
              _SelectBox(
                label: 'Year',
                value: state.yearRange == null ? 'Any' : state.yearRange!,
                width: 122,
                onChanged: (v) => onYear(v == 'Any' ? null : v),
                options: const ['Any', ..._years],
              ),
              const SizedBox(width: 8),
              _SelectBox(
                label: 'Format',
                value: state.format == null ? 'Any' : (_formats[state.format] ?? state.format!),
                width: 126,
                onChanged: (v) {
                  if (v == 'Any') {
                    onFormat(null);
                  } else {
                    final key = _formats.entries.firstWhere((e) => e.value == v).key;
                    onFormat(key);
                  }
                },
                options: const ['Any', 'TV', 'Movie', 'OVA', 'ONA'],
              ),
              const SizedBox(width: 8),
              _SelectBox(
                label: 'Status',
                value: state.status == null ? 'Any' : (_statuses[state.status] ?? state.status!),
                width: 136,
                onChanged: (v) {
                  if (v == 'Any') {
                    onStatus(null);
                  } else {
                    final key = _statuses.entries.firstWhere((e) => e.value == v).key;
                    onStatus(key);
                  }
                },
                options: const ['Any', 'Airing', 'Finished', 'Upcoming'],
              ),
              if (state.hasActiveFilters) ...[
                const SizedBox(width: 6),
                ZenkaiButton(
                  label: 'Reset (${state.filterCount})',
                  variant: ZenkaiButtonVariant.ghost,
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  tooltip: 'Reset all filters',
                  onPressed: onReset,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Segmented extends StatelessWidget {
  final List<String> values;
  final String selected;
  final ValueChanged<String> onSelect;
  const _Segmented({required this.values, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: ZenkaiColors.surfaceCard,
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        border: Border.all(color: ZenkaiColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final v in values)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(v),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: v == selected ? ZenkaiColors.surfaceElevated : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  v,
                  style: TextStyle(
                    fontFamily: ZText.sans,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: v == selected ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SelectBox extends StatelessWidget {
  final String label;
  final String value;
  final List<String> options;
  final double width;
  final ValueChanged<String> onChanged;

  const _SelectBox({
    required this.label,
    required this.value,
    this.options = const [],
    this.width = 130,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final items = options.isEmpty ? [value] : options;
    return PopupMenuButton<String>(
      tooltip: label,
      color: ZenkaiColors.surfaceModal,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        side: const BorderSide(color: ZenkaiColors.borderDefault),
      ),
      offset: const Offset(0, 42),
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final o in items)
          PopupMenuItem<String>(
            value: o,
            height: 36,
            child: Row(
              children: [
                Icon(
                  o == value ? Icons.check_rounded : Icons.circle_outlined,
                  size: 15,
                  color: o == value ? ZenkaiColors.accentPrimary : ZenkaiColors.textTertiary,
                ),
                const SizedBox(width: 8),
                Text(
                  o,
                  style: TextStyle(
                    fontFamily: ZText.sans,
                    fontSize: 13,
                    color: o == value ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 40,
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: ZenkaiColors.surfaceElevated,
          borderRadius: BorderRadius.circular(ZenkaiRadii.md),
          border: Border.all(color: ZenkaiColors.borderDefault),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '$label: $value',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.textPrimary),
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: ZenkaiColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _GenreExplore extends StatelessWidget {
  final bool compact;
  final ValueChanged<String> onPick;
  const _GenreExplore({required this.compact, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final items = const [
      ('Action', Color(0xFFE64840)),
      ('Sci-Fi', Color(0xFF4D9EFF)),
      ('Slice of Life', Color(0xFF34C77B)),
      ('Mystery', Color(0xFFE5A93C)),
      ('Fantasy', Color(0xFF9B7BFF)),
      ('Mecha', Color(0xFF4EC9C0)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Genre Exploration', style: TextStyle(fontFamily: ZText.display, fontSize: 15, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary)),
        const SizedBox(height: 10),
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final (name, tint) = items[i];
              return _GenreTile(name: name, tint: tint, onTap: () => onPick(name));
            },
          ),
        ),
      ],
    );
  }
}

class _GenreTile extends StatefulWidget {
  final String name;
  final Color tint;
  final VoidCallback onTap;
  const _GenreTile({required this.name, required this.tint, required this.onTap});

  @override
  State<_GenreTile> createState() => _GenreTileState();
}

class _GenreTileState extends State<_GenreTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 160,
          height: 72,
          decoration: BoxDecoration(
            color: _hovered ? ZenkaiColors.surfaceElevated : ZenkaiColors.surfaceCard,
            borderRadius: BorderRadius.circular(ZenkaiRadii.md),
            border: Border.all(
              color: _hovered ? widget.tint.withValues(alpha: 0.45) : ZenkaiColors.borderSubtle,
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.only(topRight: Radius.circular(ZenkaiRadii.md)),
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [widget.tint.withValues(alpha: 0.24), Colors.transparent],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.name,
                      style: const TextStyle(fontFamily: ZText.sans, fontSize: 13.5, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text('Explore genre →', style: ZText.meta.copyWith(fontSize: 11.5, color: ZenkaiColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _QuickChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ZenkaiChip(label: label, selected: selected, height: 36, onTap: onTap),
    );
  }
}

class _FilterButton extends StatelessWidget {
  final int count;
  final bool active;
  final VoidCallback onTap;
  const _FilterButton({required this.count, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ZenkaiButton(
          label: '',
          icon: Icons.tune_rounded,
          variant: ZenkaiButtonVariant.icon,
          height: 44,
          tooltip: 'Filters',
          onPressed: onTap,
          padding: EdgeInsets.zero,
        ),
        if (count > 0)
          Positioned(
            right: -4,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: ZenkaiColors.accentPrimary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: ZText.monoStyle.copyWith(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterSheet extends StatefulWidget {
  final DiscoverState state;
  final DiscoverNotifier notifier;
  const _FilterSheet({required this.state, required this.notifier});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String _mode = widget.state.mode;
  late String _sort = widget.state.sort;
  late Set<String> _genres = Set<String>.from(widget.state.genres);
  late String? _year = widget.state.yearRange;
  late String? _format = widget.state.format;
  late String? _status = widget.state.status;
  late bool _includeAdult = widget.state.includeAdult;
  late final bool _hasQuery = widget.state.query.trim().isNotEmpty;

  int get _count =>
      _genres.length +
      (_mode != 'All' ? 1 : 0) +
      (_year != null ? 1 : 0) +
      (_format != null ? 1 : 0) +
      (_status != null ? 1 : 0) +
      (_hasQuery ? 1 : 0) +
      (_includeAdult ? 1 : 0);

  void _apply() {
    widget.notifier.applyFilters(
      mode: _mode,
      sort: _sort,
      genres: _genres,
      yearRange: _year,
      format: _format,
      status: _status,
      includeAdult: _includeAdult,
    );
    Navigator.of(context).pop();
  }

  void _reset() {
    setState(() {
      _mode = 'All';
      _sort = 'Popularity';
      _genres = {};
      _year = null;
      _format = null;
      _status = null;
      _includeAdult = false;
    });
    widget.notifier.reset();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      top: false,
      child: ZenkaiSheetScroll(
        padding: EdgeInsets.fromLTRB(18, 10, 18, 16 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: const Color(0x38FFFFFF), borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text('Filter & Sort', style: ZText.h3()),
                const Spacer(),
                ZenkaiButton(
                  label: '',
                  icon: Icons.close,
                  variant: ZenkaiButtonVariant.icon,
                  height: 34,
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const _SheetLabel('Mode'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in _modes) ZenkaiChip(label: m, selected: _mode == m, height: 36, onTap: () => setState(() => _mode = m)),
              ],
            ),
            const SizedBox(height: 16),
            const _SheetLabel('Sort By'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in _sorts) ZenkaiChip(label: s, selected: _sort == s, height: 36, onTap: () => setState(() => _sort = s)),
              ],
            ),
            const SizedBox(height: 16),
            const _SheetLabel('Genres'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in _genres)
                  ZenkaiChip(
                    label: g,
                    selected: _genres.contains(g),
                    height: 36,
                    onTap: () => setState(() {
                      if (!_genres.remove(g)) _genres.add(g);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const _SheetLabel('Year'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ZenkaiChip(label: 'Any', selected: _year == null, height: 36, onTap: () => setState(() => _year = null)),
                for (final y in _years) ZenkaiChip(label: y, selected: _year == y, height: 36, onTap: () => setState(() => _year = y)),
              ],
            ),
            const SizedBox(height: 16),
            const _SheetLabel('Format'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ZenkaiChip(label: 'Any', selected: _format == null, height: 36, onTap: () => setState(() => _format = null)),
                for (final e in _formats.entries) ZenkaiChip(label: e.value, selected: _format == e.key, height: 36, onTap: () => setState(() => _format = e.key)),
              ],
            ),
            const SizedBox(height: 16),
            const _SheetLabel('Status'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ZenkaiChip(label: 'Any', selected: _status == null, height: 36, onTap: () => setState(() => _status = null)),
                for (final e in _statuses.entries) ZenkaiChip(label: e.value, selected: _status == e.key, height: 36, onTap: () => setState(() => _status = e.key)),
              ],
            ),
            const SizedBox(height: 16),
            const _SheetLabel('Adult Content'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ZenkaiChip(label: 'Off', selected: !_includeAdult, height: 36, onTap: () => setState(() => _includeAdult = false)),
                ZenkaiChip(label: 'Include 18+', selected: _includeAdult, height: 36, onTap: () => setState(() => _includeAdult = true)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ZenkaiButton(
                    label: 'Reset',
                    height: 46,
                    expanded: true,
                    onPressed: _reset,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ZenkaiButton(
                    label: _count > 0 ? 'Apply Filters ($_count)' : 'Apply Filters',
                    variant: ZenkaiButtonVariant.accent,
                    height: 46,
                    expanded: true,
                    onPressed: _apply,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetLabel extends StatelessWidget {
  final String text;
  const _SheetLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text.toUpperCase(), style: ZText.overline);
  }
}
