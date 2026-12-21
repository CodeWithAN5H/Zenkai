import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/zenkai_theme.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../shared/anime_actions.dart';

class MyAnimeScreen extends ConsumerStatefulWidget {
  const MyAnimeScreen({super.key});

  @override
  ConsumerState<MyAnimeScreen> createState() => _MyAnimeScreenState();
}

class _MyAnimeScreenState extends ConsumerState<MyAnimeScreen> {
  ListStatus _tab = ListStatus.current;
  bool _gridView = true;
  String _filter = '';
  final _filterController = TextEditingController();

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  List<Anime> _itemsFor(Map<ListStatus, List<Anime>> lists, ListStatus tab) {
    final items = <Anime>[];
    if (tab == ListStatus.current) {
      items.addAll(lists[ListStatus.current] ?? const []);
      items.addAll(lists[ListStatus.repeating] ?? const []);
    } else {
      items.addAll(lists[tab] ?? const []);
    }
    if (_filter.trim().isNotEmpty) {
      final q = _filter.trim().toLowerCase();
      items.removeWhere((a) => !a.title.toLowerCase().contains(q));
    }
    return items;
  }

  int _countFor(Map<ListStatus, List<Anime>> lists, ListStatus tab) {
    if (tab == ListStatus.current) {
      return (lists[ListStatus.current]?.length ?? 0) + (lists[ListStatus.repeating]?.length ?? 0);
    }
    return lists[tab]?.length ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    // Use the mobile header on phones and medium-width layouts too; the wide
    // header row overflows below desktop widths.
    final compact = MediaQuery.sizeOf(context).width < 1024;
    final authAsync = ref.watch(authProvider);
    final auth = authAsync.value;
    final listsAsync = ref.watch(myAnimeProvider);

    if (auth == null || auth.token == null) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 12 : 24),
        child: ZenkaiStatePanel(
          title: 'Connect your AniList account',
          description: 'Track Watching, Planning, Completed, Paused, and Dropped lists. Progress syncs across Windows and Android whenever you sign in.',
          icon: Icons.sync_outlined,
          actions: [
            ZenkaiButton(
              label: 'Connect AniList',
              variant: ZenkaiButtonVariant.accent,
              onPressed: () => context.go('/settings'),
            ),
            ZenkaiButton(
              label: 'Browse Discover',
              onPressed: () => context.go('/discover'),
            ),
          ],
        ),
      );
    }

    if (auth.profile == null) {
      return ZenkaiStatePanel(
        title: 'AniList is temporarily unavailable',
        description: auth.warning ?? 'Your session is saved, but AniList could not be reached. Check your connection and try again.',
        isError: true,
        icon: Icons.cloud_off_outlined,
        actions: [
          ZenkaiButton(
            label: 'Retry',
            variant: ZenkaiButtonVariant.accent,
            onPressed: () {
              ref.read(authProvider.notifier).refresh();
              ref.invalidate(myAnimeProvider);
            },
          ),
          ZenkaiButton(label: 'Settings', onPressed: () => context.go('/settings')),
        ],
      );
    }

    final tabs = const [ListStatus.current, ListStatus.planning, ListStatus.completed, ListStatus.paused, ListStatus.dropped];

    Widget content;
    if (listsAsync.isLoading && listsAsync.value == null) {
      content = compact
          ? Column(
              children: List.generate(4, (_) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    const SkeletonBox(width: 58, height: 84, radius: 6),
                    const SizedBox(width: 12),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        SkeletonBox(height: 14, radius: 4),
                        SizedBox(height: 8),
                        SkeletonBox(width: 120, height: 11, radius: 4),
                        SizedBox(height: 10),
                        SkeletonBox(height: 3, radius: 2),
                      ],
                    )),
                  ],
                ),
              )),
            )
          : ResponsivePosterGrid(children: List.generate(10, (_) => const PosterSkeleton(width: double.infinity)));
    } else if (listsAsync.hasError) {
      content = ZenkaiStatePanel(
        title: 'Unable to load your AniList lists',
        description: listsAsync.error.toString().replaceFirst('AniListException: ', ''),
        isError: true,
        icon: Icons.cloud_off_outlined,
        actions: [
          ZenkaiButton(
            label: 'Retry Request',
            variant: ZenkaiButtonVariant.accent,
            onPressed: () => ref.invalidate(myAnimeProvider),
          ),
        ],
      );
    } else {
      final lists = listsAsync.value ?? const <ListStatus, List<Anime>>{};
      final items = _itemsFor(lists, _tab);
      if (items.isEmpty) {
        content = Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: ZenkaiStatePanel(
            title: _filter.isNotEmpty ? 'No matches in ${_tab.label}' : 'No ${_tab.label.toLowerCase()} anime right now',
            description: _filter.isNotEmpty
                ? 'No titles matched "$_filter". Clear the filter to see your ${_tab.label} list.'
                : 'Anime you mark as ${_tab.label} on AniList will appear here.',
            icon: Icons.movie_filter_outlined,
            actions: [
              if (_filter.isNotEmpty)
                ZenkaiButton(
                  label: 'Clear Filter',
                  onPressed: () {
                    _filterController.clear();
                    setState(() => _filter = '');
                  },
                )
              else
                ZenkaiButton(
                  label: 'Browse Discover',
                  variant: ZenkaiButtonVariant.primaryLight,
                  onPressed: () => context.go('/discover'),
                ),
            ],
          ),
        );
      } else if (compact) {
        content = _MobileList(items: items, grid: _gridView);
      } else if (_gridView) {
        content = ResponsivePosterGrid(
          children: [
            for (final a in items)
              _MyAnimePoster(anime: a),
          ],
        );
      } else {
        content = Column(
          children: [
            for (final a in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _CompactRow(anime: a)),
          ],
        );
      }
    }

    final header = compact
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('My Anime', style: ZText.h1(compact: true)),
                    const Spacer(),
                    ZenkaiButton(
                      label: '',
                      icon: Icons.sync_rounded,
                      variant: ZenkaiButtonVariant.icon,
                      height: 38,
                      tooltip: 'Sync AniList',
                      onPressed: () => _sync(context),
                    ),
                    const SizedBox(width: 8),
                    ZenkaiButton(
                      label: '',
                      icon: _gridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
                      variant: ZenkaiButtonVariant.icon,
                      height: 38,
                      tooltip: _gridView ? 'List view' : 'Grid view',
                      onPressed: () => setState(() => _gridView = !_gridView),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('@${auth.profile!.name} • Synced with AniList', style: ZText.meta),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final t in tabs)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ZenkaiChip(
                            label: '${t.label} (${_countFor(listsAsync.value ?? const {}, t)})',
                            selected: _tab == t,
                            height: 38,
                            onTap: () => setState(() => _tab = t),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ZenkaiSearchField(
                  controller: _filterController,
                  hint: 'Filter your list...',
                  height: 42,
                  onChanged: (v) => setState(() => _filter = v),
                ),
                const SizedBox(height: 14),
              ],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('My Anime', style: ZText.h1()),
                  const SizedBox(width: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: ZenkaiColors.surfaceCard,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: ZenkaiColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 6, height: 6, decoration: const BoxDecoration(color: ZenkaiColors.success, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Text('@${auth.profile!.name} • Synced with AniList', style: ZText.meta.copyWith(fontSize: 12)),
                      ],
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 220,
                    child: ZenkaiSearchField(
                      controller: _filterController,
                      hint: 'Filter your list...',
                      height: 38,
                      onChanged: (v) => setState(() => _filter = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ZenkaiButton(
                    label: 'Sync',
                    icon: Icons.sync_rounded,
                    height: 38,
                    onPressed: () => _sync(context),
                  ),
                  const SizedBox(width: 8),
                  ZenkaiButton(
                    label: '',
                    icon: _gridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
                    variant: ZenkaiButtonVariant.icon,
                    height: 38,
                    tooltip: _gridView ? 'Compact list view' : 'Poster grid view',
                    onPressed: () => setState(() => _gridView = !_gridView),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: ZenkaiColors.borderSubtle)),
                ),
                child: Row(
                  children: [
                    for (final t in tabs)
                      _CategoryTab(
                        label: t.label,
                        count: _countFor(listsAsync.value ?? const {}, t),
                        active: _tab == t,
                        onTap: () => setState(() => _tab = t),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        if (compact)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: content,
          )
        else
          content,
        if (compact) const SizedBox(height: 24),
      ],
    );
  }

  Future<void> _sync(BuildContext context) async {
    try {
      await ref.read(myAnimeProvider.notifier).refresh();
      if (context.mounted) ZenkaiToast.show(context, 'AniList lists synced');
    } catch (e) {
      if (context.mounted) {
        ZenkaiToast.show(context, e.toString().replaceFirst('AniListException: ', ''), type: ToastType.error);
      }
    }
  }
}

class _CategoryTab extends StatefulWidget {
  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;
  const _CategoryTab({required this.label, required this.count, required this.active, required this.onTap});

  @override
  State<_CategoryTab> createState() => _CategoryTabState();
}

class _CategoryTabState extends State<_CategoryTab> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: widget.active ? ZenkaiColors.accentPrimary : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: TextStyle(
                  fontFamily: ZText.sans,
                  fontSize: 14,
                  fontWeight: widget.active ? FontWeight.w600 : FontWeight.w500,
                  color: widget.active || _hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: ZenkaiColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${widget.count}',
                  style: ZText.monoStyle.copyWith(fontSize: 11, color: ZenkaiColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Desktop poster card with +1 and menu
// ---------------------------------------------------------------------------

class _MyAnimePoster extends ConsumerWidget {
  final Anime anime;
  const _MyAnimePoster({required this.anime});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = anime.listEntry;
    final progress = entry?.progress ?? 0;
    final total = anime.episodes;
    return PosterCard(
      anime: anime,
      showProgress: true,
      badgeText: anime.isAiring ? 'EP ${progress + 1} NEXT' : anime.formatLabel.toUpperCase(),
      onTap: () => context.go('/anime/${anime.id}'),
      onPlay: () => context.go('/watch/${anime.id}/${progress < (total ?? 1 << 20) ? progress + 1 : progress}'),
      footer: Row(
        children: [
          Expanded(
            child: Text(
              total != null ? '$progress / $total eps' : '$progress eps',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ZText.meta.copyWith(fontSize: 12),
            ),
          ),
          _PlusOneButton(anime: anime, progress: progress, total: total, compact: true),
          const SizedBox(width: 4),
          _MenuButton(anime: anime),
        ],
      ),
    );
  }
}

class _PlusOneButton extends ConsumerWidget {
  final Anime anime;
  final int progress;
  final int? total;
  final bool compact;
  const _PlusOneButton({required this.anime, required this.progress, this.total, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atEnd = total != null && progress >= total!;
    final size = compact ? 36.0 : 40.0;
    return Opacity(
      opacity: atEnd ? 0.4 : 1,
      child: ZenkaiButton(
        label: '+1',
        height: size,
        padding: EdgeInsets.zero,
        onPressed: atEnd ? null : () => changeAnimeProgress(context, ref, anime, progress + 1),
        tooltip: atEnd ? 'Completed' : 'Increment episode progress',
      ),
    );
  }
}

class _MenuButton extends ConsumerWidget {
  final Anime anime;
  const _MenuButton({required this.anime});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ZenkaiButton(
      label: '',
      icon: Icons.more_horiz_rounded,
      height: 36,
      padding: EdgeInsets.zero,
      tooltip: 'Change status',
      onPressed: () => showAnimeStatusSheet(context, ref, anime),
    );
  }
}

// ---------------------------------------------------------------------------
// Desktop compact list row
// ---------------------------------------------------------------------------

class _CompactRow extends ConsumerWidget {
  final Anime anime;
  const _CompactRow({required this.anime});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = anime.listEntry;
    final progress = entry?.progress ?? 0;
    final total = anime.episodes;
    final frac = (total != null && total > 0) ? (progress / total).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: ZenkaiColors.surfaceCard,
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        border: Border.all(color: ZenkaiColors.borderSubtle),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(width: 40, height: 56, child: ZenkaiImage(url: anime.coverUrl, cacheWidth: 160)),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(anime.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZText.cardTitle()),
                const SizedBox(height: 3),
                Text('${anime.formatLabel} • ${anime.statusLabel}', style: ZText.meta),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(total != null ? '$progress / $total' : '$progress', style: ZText.monoStyle.copyWith(fontSize: 12)),
                      const SizedBox(height: 6),
                      ZenkaiProgressBar(value: frac),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ZenkaiButton(
                  label: '',
                  icon: Icons.remove,
                  height: 32,
                  variant: ZenkaiButtonVariant.secondary,
                  padding: EdgeInsets.zero,
                  tooltip: 'Decrease progress',
                  onPressed: progress > 0 ? () => changeAnimeProgress(context, ref, anime, progress - 1, showToast: false) : null,
                ),
                const SizedBox(width: 6),
                ZenkaiButton(
                  label: '',
                  icon: Icons.add,
                  height: 32,
                  variant: ZenkaiButtonVariant.secondary,
                  padding: EdgeInsets.zero,
                  tooltip: 'Increase progress',
                  onPressed: (total == null || progress < total) ? () => changeAnimeProgress(context, ref, anime, progress + 1, showToast: false) : null,
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 72,
            child: Text(
              entry?.score != null && entry!.score! > 0 ? '★ ${entry.score}' : '—',
              style: ZText.monoStyle.copyWith(fontSize: 12, color: ZenkaiColors.warning),
            ),
          ),
          const SizedBox(width: 10),
          _StatusPill(anime: anime),
          const SizedBox(width: 10),
          ZenkaiButton(
            label: 'Resume',
            icon: Icons.play_arrow_rounded,
            height: 34,
            variant: ZenkaiButtonVariant.accent,
            onPressed: () => context.go('/watch/${anime.id}/${progress < (total ?? 1 << 20) ? progress + 1 : progress}'),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends ConsumerWidget {
  final Anime anime;
  const _StatusPill({required this.anime});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = anime.listEntry;
    final status = entry?.status;
    final color = switch (status) {
      ListStatus.current || ListStatus.repeating => ZenkaiColors.accentPrimary,
      ListStatus.completed => ZenkaiColors.success,
      ListStatus.planning => ZenkaiColors.info,
      ListStatus.paused => ZenkaiColors.warning,
      ListStatus.dropped => ZenkaiColors.error,
      null => ZenkaiColors.textSecondary,
    };
    return Builder(builder: (ctx) {
      return InkWell(
        onTap: () => showAnimeStatusSheet(ctx, ref, anime),
        borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: ZenkaiColors.surfaceElevated,
            borderRadius: BorderRadius.circular(ZenkaiRadii.sm),
            border: Border.all(color: ZenkaiColors.borderDefault),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(status?.label ?? 'Add', style: const TextStyle(fontFamily: ZText.sans, fontSize: 12.5, color: ZenkaiColors.textPrimary)),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down, size: 15, color: ZenkaiColors.textSecondary),
            ],
          ),
        ),
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Mobile list & grid
// ---------------------------------------------------------------------------

class _MobileList extends ConsumerWidget {
  final List<Anime> items;
  final bool grid;
  const _MobileList({required this.items, required this.grid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (grid) {
      return ResponsivePosterGrid(
        children: [
          for (final a in items)
            PosterCard(
              anime: a,
              compact: true,
              showProgress: true,
              badgeText: a.isAiring ? 'AIRING' : a.formatLabel.toUpperCase(),
              onTap: () => context.go('/anime/${a.id}'),
              footer: Row(
                children: [
                  Expanded(child: Text('${a.listEntry?.progress ?? 0} / ${a.episodes ?? '?'} eps', style: ZText.meta.copyWith(fontSize: 11))),
                  _PlusOneButton(anime: a, progress: a.listEntry?.progress ?? 0, total: a.episodes, compact: true),
                ],
              ),
            ),
        ],
      );
    }
    return Column(
      children: [
        for (final a in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MobileCard(anime: a),
          ),
      ],
    );
  }
}

class _MobileCard extends ConsumerWidget {
  final Anime anime;
  const _MobileCard({required this.anime});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = anime.listEntry?.progress ?? 0;
    final total = anime.episodes;
    final frac = (total != null && total > 0) ? (progress / total).clamp(0.0, 1.0) : 0.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.go('/anime/${anime.id}'),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: ZenkaiColors.surfaceCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ZenkaiColors.borderSubtle),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(width: 58, height: 84, child: ZenkaiImage(url: anime.coverUrl, cacheWidth: 200)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          anime.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ZText.cardTitle(compact: true),
                        ),
                      ),
                      if (anime.isAdult) ...[
                        const SizedBox(width: 6),
                        const MonoBadge('18+', color: Colors.white, background: Color(0xD9C0392B)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    total != null ? '$progress / $total eps • ${anime.statusLabel}' : '$progress eps • ${anime.statusLabel}',
                    style: ZText.monoStyle.copyWith(fontSize: 11.5, color: ZenkaiColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  ZenkaiProgressBar(value: frac),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _PlusOneButton(anime: anime, progress: progress, total: total),
            const SizedBox(width: 6),
            Builder(
              builder: (ctx) => ZenkaiButton(
                label: '',
                icon: Icons.more_horiz_rounded,
                variant: ZenkaiButtonVariant.icon,
                height: 40,
                padding: EdgeInsets.zero,
                tooltip: 'Edit status',
                onPressed: () => showAnimeStatusSheet(ctx, ref, anime),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
