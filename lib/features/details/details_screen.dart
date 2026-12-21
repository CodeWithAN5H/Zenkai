import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/async_value_x.dart';
import '../../core/theme/zenkai_theme.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../shared/anime_actions.dart';

class DetailsScreen extends ConsumerStatefulWidget {
  final int animeId;
  const DetailsScreen({super.key, required this.animeId});

  @override
  ConsumerState<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends ConsumerState<DetailsScreen> {
  bool _synopsisExpanded = false;
  bool _metaExpanded = false;
  int _chunk = 0;
  bool _newestFirst = false;
  bool _unwatchedOnly = false;

  static const _chunkSize = 12;

  void _goBack() {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      context.go('/');
    }
  }

  int _resumeEpisode(Anime anime, WatchProgress? local) {
    final entry = anime.listEntry;
    final total = anime.episodes ?? 0;
    if (local != null) {
      if (!local.isFinished) return local.episode;
      final next = local.episode + 1;
      if (total > 0 && next <= total) return next;
      return local.episode;
    }
    final watched = entry?.progress ?? 0;
    if (watched <= 0) return 1;
    if (total > 0 && watched >= total) return watched;
    return watched + 1;
  }

  bool _isWatched(EpisodeInfo ep, Anime anime, WatchProgress? local) {
    final entry = anime.listEntry;
    if (entry != null && ep.number <= entry.progress) return true;
    if (local != null && local.episode == ep.number && local.isFinished) return true;
    if (local != null && local.episode > ep.number) return true;
    return false;
  }

  double _episodeProgress(EpisodeInfo ep, WatchProgress? local) {
    if (local == null || local.episode != ep.number) return 0;
    return local.isFinished ? 0 : local.fraction;
  }

  @override
  Widget build(BuildContext context) {
    final compact = isCompact(context);
    final detailsAsync = ref.watch(detailsProvider(widget.animeId));

    return detailsAsync.safeWhen(
      loading: () => _DetailsSkeleton(compact: compact, onBack: _goBack),
      error: (e, _) => Center(
        child: ZenkaiStatePanel(
          title: 'Failed to load anime details',
          description: e.toString().replaceFirst('AniListException: ', ''),
          isError: true,
          icon: Icons.cloud_off_outlined,
          actions: [
            ZenkaiButton(
              label: 'Retry Request',
              variant: ZenkaiButtonVariant.accent,
              onPressed: () => ref.invalidate(detailsProvider(widget.animeId)),
            ),
            ZenkaiButton(label: 'Go Back', onPressed: _goBack),
          ],
        ),
      ),
      data: (details) {
        final anime = withFreshEntry(ref, details.anime);
        final local = ref.watch(progressProvider)[anime.id];
        final catalogAsync = ref.watch(episodeCatalogProvider(widget.animeId));
        return compact
            ? _buildMobile(context, details, anime, local, catalogAsync, ref)
            : _buildDesktop(context, details, anime, local, catalogAsync, ref);
      },
    );
  }

  // -------------------------------------------------------------------------
  // Desktop
  // -------------------------------------------------------------------------

  Widget _buildDesktop(
    BuildContext context,
    AnimeDetails details,
    Anime anime,
    WatchProgress? local,
    AsyncValue<EpisodeCatalog?> catalogAsync,
    WidgetRef ref,
  ) {
    final resume = _resumeEpisode(anime, local);
    final synopsis = anime.description ?? 'No synopsis available for this title.';

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DetailsBanner(anime: anime, height: 320, onBack: _goBack, compact: false),
          Transform.translate(
            offset: const Offset(0, -115),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1440),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 0, 32, 64),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _Poster(
                            url: anime.coverUrl,
                            width: 210,
                            radius: ZenkaiRadii.md,
                            shadow: true,
                          ),
                          const SizedBox(width: 28),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    anime.formatLabel.toUpperCase(),
                                    if (anime.seasonLabel.isNotEmpty) anime.seasonLabel.toUpperCase(),
                                    if (anime.studio != null) anime.studio!.toUpperCase(),
                                  ].join(' • '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ZText.overline,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(child: Text(anime.title, style: ZText.h1().copyWith(fontSize: 34, height: 1.15))),
                                    if (anime.isAdult) ...[
                                      const SizedBox(width: 10),
                                      const MonoBadge('18+', color: Colors.white, background: Color(0xD9C0392B)),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    if (anime.nativeTitle != null) anime.nativeTitle!,
                                    if (anime.romaji != null) anime.romaji!,
                                  ].join('  •  '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontFamily: ZText.sans, fontSize: 13.5, color: ZenkaiColors.textSecondary),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 6,
                                  children: [
                                    if (anime.score != null)
                                      Text(
                                        '★ ${anime.scoreLabel} · ${anime.score! >= 8 ? 'High score' : 'Rated'}',
                                        style: const TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.warning, fontWeight: FontWeight.w600),
                                      ),
                                    Text(
                                      [
                                        if (anime.episodes != null) '${anime.episodes} Episodes',
                                        if (anime.duration != null) '${anime.duration}m',
                                      ].join(' (${anime.duration ?? '-'} / ep)').replaceFirst(' (${anime.duration ?? '-'} / ep)', anime.duration != null ? ' (${anime.duration}m)' : ''),
                                      style: const TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textSecondary),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: anime.isAiring ? ZenkaiColors.success : ZenkaiColors.textSecondary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          anime.statusLabel,
                                          style: TextStyle(
                                            fontFamily: ZText.sans,
                                            fontSize: 13,
                                            color: anime.isAiring ? ZenkaiColors.success : ZenkaiColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final g in anime.genres)
                                      ZenkaiChip(
                                        label: g,
                                        height: 28,
                                        onTap: () {
                                          ref.read(discoverProvider.notifier).applyPreset(genres: {g}, mode: 'All');
                                          context.go('/discover');
                                        },
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                _ActionBar(
                                  anime: anime,
                                  resume: resume,
                                  onWatch: () => context.go('/watch/${anime.id}/$resume'),
                                  onRefresh: _refreshEpisodes,
                                  compact: false,
                                ),
                                const SizedBox(height: 14),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 640),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        synopsis,
                                        maxLines: _synopsisExpanded ? null : 4,
                                        overflow: _synopsisExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: ZText.sans,
                                          fontSize: 14.5,
                                          height: 1.6,
                                          color: ZenkaiColors.textSynopsis,
                                        ),
                                      ),
                                      if (synopsis.length > 240)
                                        GestureDetector(
                                          onTap: () => setState(() => _synopsisExpanded = !_synopsisExpanded),
                                          child: Padding(
                                            padding: const EdgeInsets.only(top: 4),
                                            child: Text(
                                              _synopsisExpanded ? 'Show less' : 'Read more',
                                              style: const TextStyle(
                                                fontFamily: ZText.sans,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: ZenkaiColors.accentText,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 34),
                      LayoutBuilder(builder: (context, constraints) {
                        final narrow = constraints.maxWidth < 1010;
                        final episodes = _EpisodesSection(
                          anime: anime,
                          local: local,
                          catalogAsync: catalogAsync,
                          chunk: _chunk,
                          chunkSize: _chunkSize,
                          newestFirst: _newestFirst,
                          unwatchedOnly: _unwatchedOnly,
                          compact: false,
                          isWatched: (ep) => _isWatched(ep, anime, local),
                          episodeProgress: (ep) => _episodeProgress(ep, local),
                          onChunk: (c) => setState(() => _chunk = c),
                          onToggleSort: () => setState(() => _newestFirst = !_newestFirst),
                          onToggleUnwatched: () => setState(() => _unwatchedOnly = !_unwatchedOnly),
                          onRetry: _refreshEpisodes,
                          onPlay: (ep) => context.go('/watch/${anime.id}/${ep.number}'),
                        );
                        final meta = _MetaRail(anime: anime, catalogAsync: catalogAsync);
                        final related = details.relations.isEmpty
                            ? const SizedBox.shrink()
                            : _RelatedList(relations: details.relations, onTap: (id) => context.go('/anime/$id'));
                        final recs = details.recommendations.isEmpty
                            ? const SizedBox.shrink()
                            : _Recommendations(items: details.recommendations, onTap: (id) => context.go('/anime/$id'));

                        if (narrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [meta, const SizedBox(height: 24), episodes, const SizedBox(height: 24), related, recs],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: episodes),
                                const SizedBox(width: 32),
                                SizedBox(
                                  width: 300,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [meta, const SizedBox(height: 20), related],
                                  ),
                                ),
                              ],
                            ),
                            recs,
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Mobile
  // -------------------------------------------------------------------------

  Widget _buildMobile(
    BuildContext context,
    AnimeDetails details,
    Anime anime,
    WatchProgress? local,
    AsyncValue<EpisodeCatalog?> catalogAsync,
    WidgetRef ref,
  ) {
    final resume = _resumeEpisode(anime, local);
    final synopsis = anime.description ?? 'No synopsis available for this title.';
    final topInset = MediaQuery.paddingOf(context).top;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              SizedBox(
                height: 240,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: 0.75,
                      child: ZenkaiImage(url: anime.bannerUrl ?? anime.coverUrl, cacheWidth: 900, fallbackLabel: null),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x4D0B0C0F), Color(0xFF0B0C0F)],
                          stops: [0.0, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: topInset > 0 ? topInset + 8 : 14,
                left: 14,
                child: ZenkaiButton(
                  label: '',
                  icon: Icons.arrow_back_rounded,
                  variant: ZenkaiButtonVariant.icon,
                  height: 40,
                  padding: EdgeInsets.zero,
                  tooltip: 'Back',
                  onPressed: _goBack,
                ),
              ),
              Positioned(
                top: topInset > 0 ? topInset + 8 : 14,
                right: 14,
                child: ZenkaiButton(
                  label: '',
                  icon: Icons.refresh_rounded,
                  variant: ZenkaiButtonVariant.icon,
                  height: 40,
                  padding: EdgeInsets.zero,
                  tooltip: 'Refresh episodes',
                  onPressed: _refreshEpisodes,
                ),
              ),
            ],
          ),
          Transform.translate(
            offset: const Offset(0, -64),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _Poster(url: anime.coverUrl, width: 108, radius: ZenkaiRadii.md, shadow: true),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [anime.formatLabel.toUpperCase(), if (anime.seasonLabel.isNotEmpty) anime.seasonLabel.toUpperCase()].join(' • '),
                              style: ZText.overline,
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(child: Text(anime.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ZText.h1(compact: true))),
                                if (anime.isAdult) ...[
                                  const SizedBox(width: 8),
                                  const MonoBadge('18+', color: Colors.white, background: Color(0xD9C0392B)),
                                ],
                              ],
                            ),
                            if (anime.nativeTitle != null) ...[
                              const SizedBox(height: 3),
                              Text(
                                anime.nativeTitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontFamily: ZText.sans, fontSize: 12, color: ZenkaiColors.textSecondary),
                              ),
                            ],
                            const SizedBox(height: 5),
                            Text.rich(
                              TextSpan(
                                style: const TextStyle(fontFamily: ZText.sans, fontSize: 12, color: ZenkaiColors.textSecondary),
                                children: [
                                  if (anime.score != null)
                                    TextSpan(
                                      text: '★ ${anime.scoreLabel}  ',
                                      style: const TextStyle(color: ZenkaiColors.warning, fontWeight: FontWeight.w600),
                                    ),
                                  TextSpan(
                                    text: [
                                      if (anime.episodes != null) '${anime.episodes} eps',
                                      anime.statusLabel,
                                    ].join(' • '),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ZenkaiButton(
                          label: resume > 1 ? 'Resume Ep ${formatEpisodeNumber(resume)}' : 'Watch Ep 01',
                          icon: Icons.play_arrow_rounded,
                          variant: ZenkaiButtonVariant.accent,
                          height: 48,
                          expanded: true,
                          onPressed: () => context.go('/watch/${anime.id}/$resume'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Builder(builder: (ctx) {
                        final entry = anime.listEntry;
                        return ZenkaiButton(
                          label: entry != null
                              ? '${entry.status.label} (${entry.progress}/${anime.episodes ?? '?'})'
                              : 'Add to List',
                          height: 48,
                          onPressed: () {
                            final auth = ref.read(authProvider).value;
                            if (auth?.token == null) {
                              showConnectAniListSheet(ctx);
                            } else {
                              showAnimeStatusSheet(ctx, ref, anime);
                            }
                          },
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 30,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final g in anime.genres)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ZenkaiChip(
                              label: g,
                              height: 28,
                              onTap: () {
                                ref.read(discoverProvider.notifier).applyPreset(genres: {g}, mode: 'All');
                                context.go('/discover');
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutQuart,
                    alignment: Alignment.topCenter,
                    child: Text(
                      synopsis,
                      maxLines: _synopsisExpanded ? null : 3,
                      overflow: _synopsisExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: ZText.sans, fontSize: 13.5, height: 1.55, color: ZenkaiColors.textSynopsis),
                    ),
                  ),
                  if (synopsis.length > 170)
                    GestureDetector(
                      onTap: () => setState(() => _synopsisExpanded = !_synopsisExpanded),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 4),
                        child: Text(
                          _synopsisExpanded ? 'Show less' : 'Read more',
                          style: const TextStyle(fontFamily: ZText.sans, fontSize: 13, fontWeight: FontWeight.w600, color: ZenkaiColors.accentText),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  // Collapsible details accordion.
                  Container(
                    decoration: BoxDecoration(
                      color: ZenkaiColors.surfaceCard,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ZenkaiColors.borderSubtle),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        InkWell(
                          onTap: () => setState(() => _metaExpanded = !_metaExpanded),
                          splashColor: Colors.transparent,
                          highlightColor: Colors.transparent,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                const Text(
                                  'Details',
                                  style: TextStyle(fontFamily: ZText.sans, fontSize: 14, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary),
                                ),
                                const Spacer(),
                                Text(anime.studio ?? anime.formatLabel, style: ZText.meta.copyWith(fontSize: 12)),
                                const SizedBox(width: 6),
                                Icon(_metaExpanded ? Icons.expand_less : Icons.expand_more, size: 18, color: ZenkaiColors.textSecondary),
                              ],
                            ),
                          ),
                        ),
                        AnimatedCrossFade(
                          duration: const Duration(milliseconds: 200),
                          crossFadeState: _metaExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                          firstChild: const SizedBox(width: double.infinity),
                          secondChild: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                            child: Column(
                              children: [
                                _MetaRow('Studio', anime.studio ?? 'Unknown'),
                                _MetaRow('Format', anime.formatLabel),
                                _MetaRow('Source', _sourceLabel(anime)),
                                _MetaRow('Season', anime.seasonLabel.isEmpty ? 'Unknown' : anime.seasonLabel),
                                _MetaRow('Status', anime.statusLabel),
                                if (anime.synonyms.isNotEmpty) _MetaRow('Synonyms', anime.synonyms.take(2).join(', ')),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _EpisodesSection(
                    anime: anime,
                    local: local,
                    catalogAsync: catalogAsync,
                    chunk: _chunk,
                    chunkSize: _chunkSize,
                    newestFirst: _newestFirst,
                    unwatchedOnly: _unwatchedOnly,
                    compact: true,
                    isWatched: (ep) => _isWatched(ep, anime, local),
                    episodeProgress: (ep) => _episodeProgress(ep, local),
                    onChunk: (c) => setState(() => _chunk = c),
                    onToggleSort: () => setState(() => _newestFirst = !_newestFirst),
                    onToggleUnwatched: () => setState(() => _unwatchedOnly = !_unwatchedOnly),
                    onRetry: _refreshEpisodes,
                    onPlay: (ep) => context.go('/watch/${anime.id}/${ep.number}'),
                  ),
                  if (details.relations.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _RelatedList(relations: details.relations, onTap: (id) => context.go('/anime/$id')),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _sourceLabel(Anime anime) {
    // Source is not part of the compact media query; derive nothing fake.
    return 'See AniList';
  }

  void _refreshEpisodes() {
    ref.invalidate(episodeCatalogProvider(widget.animeId));
    ref.invalidate(detailsProvider(widget.animeId));
    ZenkaiToast.show(context, 'Refreshing AniBridge episode mapping');
  }
}

// ---------------------------------------------------------------------------
// Shared pieces
// ---------------------------------------------------------------------------

class _DetailsBanner extends StatelessWidget {
  final Anime anime;
  final double height;
  final VoidCallback onBack;
  final bool compact;

  const _DetailsBanner({required this.anime, required this.height, required this.onBack, required this.compact});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: 0.72,
            child: ZenkaiImage(url: anime.bannerUrl ?? anime.coverUrl, cacheWidth: 1600, fallbackLabel: null),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x730B0C0F), Color(0xD10B0C0F), Color(0xFF0B0C0F)],
                stops: [0.0, 0.72, 1.0],
              ),
            ),
          ),
          Positioned(
            top: 20,
            left: 32,
            child: ZenkaiButton(
              label: 'Back',
              icon: Icons.arrow_back_rounded,
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              onPressed: onBack,
            ),
          ),
        ],
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  final String? url;
  final double width;
  final double radius;
  final bool shadow;

  const _Poster({required this.url, required this.width, required this.radius, this.shadow = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: ZenkaiColors.borderDefault),
        boxShadow: shadow ? const [BoxShadow(color: Color(0xA6000000), blurRadius: 36, offset: Offset(0, 18))] : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(aspectRatio: 2 / 3, child: ZenkaiImage(url: url, cacheWidth: 500)),
    );
  }
}

class _ActionBar extends ConsumerWidget {
  final Anime anime;
  final int resume;
  final VoidCallback onWatch;
  final VoidCallback onRefresh;
  final bool compact;

  const _ActionBar({
    required this.anime,
    required this.resume,
    required this.onWatch,
    required this.onRefresh,
    required this.compact,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider).value;
    final connected = auth?.token != null;
    final entry = anime.listEntry;
    final progress = entry?.progress ?? 0;
    final total = anime.episodes;

    final watchLabel = progress > 0 || resume > 1 ? 'Resume Episode $resume' : 'Watch Episode 1';

    Future<void> pickStatus(ListStatus? next, {bool remove = false}) async {
      if (remove) {
        await removeFromList(context, ref, anime);
      } else if (next != null) {
        await setAnimeStatus(context, ref, anime, next);
      }
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ZenkaiButton(
          label: watchLabel,
          icon: Icons.play_arrow_rounded,
          variant: ZenkaiButtonVariant.accent,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          onPressed: onWatch,
        ),
        if (!connected)
          ZenkaiButton(
            label: '+ Connect AniList',
            height: 44,
            onPressed: () {
              if (compact) {
                showConnectAniListSheet(context);
              } else {
                context.go('/settings');
              }
            },
          )
        else if (!compact)
          PopupMenuButton<String>(
            tooltip: 'Set list status',
            color: ZenkaiColors.surfaceModal,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ZenkaiRadii.md),
              side: const BorderSide(color: ZenkaiColors.borderDefault),
            ),
            offset: const Offset(0, 46),
            onSelected: (value) {
              if (value == 'remove') {
                pickStatus(null, remove: true);
              } else {
                pickStatus(ListStatus.values.firstWhere((s) => s.apiValue == value));
              }
            },
            itemBuilder: (context) => [
              for (final s in [ListStatus.current, ListStatus.planning, ListStatus.completed, ListStatus.paused, ListStatus.dropped])
                PopupMenuItem<String>(
                  value: s.apiValue,
                  height: 36,
                  child: Row(
                    children: [
                      Icon(s == entry?.status ? Icons.check_rounded : Icons.circle_outlined, size: 15, color: s == entry?.status ? ZenkaiColors.accentPrimary : ZenkaiColors.textTertiary),
                      const SizedBox(width: 8),
                      Text(s.label, style: const TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textPrimary)),
                    ],
                  ),
                ),
              if (entry != null) ...[
                const PopupMenuDivider(height: 8),
                const PopupMenuItem<String>(
                  value: 'remove',
                  height: 36,
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, size: 15, color: ZenkaiColors.accentText),
                      SizedBox(width: 8),
                      Text('Remove from List', style: TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.accentText)),
                    ],
                  ),
                ),
              ],
            ],
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: ZenkaiColors.surfaceElevated,
                borderRadius: BorderRadius.circular(ZenkaiRadii.md),
                border: Border.all(color: ZenkaiColors.borderDefault),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (entry != null) ...[
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: _statusColor(entry.status), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    entry != null ? entry.status.label : '+ Add to List',
                    style: const TextStyle(fontFamily: ZText.sans, fontSize: 14, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: ZenkaiColors.textSecondary),
                ],
              ),
            ),
          )
        else
          ZenkaiButton(
            label: entry != null ? entry.status.label : 'Add to List',
            height: 44,
            onPressed: () => showAnimeStatusSheet(context, ref, anime),
          ),
        if (entry != null)
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: ZenkaiColors.surfaceCard,
              borderRadius: BorderRadius.circular(ZenkaiRadii.md),
              border: Border.all(color: ZenkaiColors.borderDefault),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _StepBtn(
                  icon: Icons.remove,
                  onTap: progress > 0 ? () => changeAnimeProgress(context, ref, anime, progress - 1) : null,
                  tooltip: 'Decrease episode',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    total != null ? '$progress / $total' : '$progress',
                    style: ZText.monoStyle.copyWith(fontSize: 13),
                  ),
                ),
                _StepBtn(
                  icon: Icons.add,
                  onTap: (total == null || progress < total) ? () => changeAnimeProgress(context, ref, anime, progress + 1) : null,
                  tooltip: 'Increase episode',
                ),
              ],
            ),
          ),
        if (!compact)
          ZenkaiButton(
            label: '',
            icon: Icons.refresh_rounded,
            variant: ZenkaiButtonVariant.icon,
            height: 44,
            padding: EdgeInsets.zero,
            tooltip: 'Refresh AniBridge episode mapping',
            onPressed: onRefresh,
          ),
      ],
    );
  }
}

Color _statusColor(ListStatus status) {
  return switch (status) {
    ListStatus.current || ListStatus.repeating => ZenkaiColors.accentPrimary,
    ListStatus.completed => ZenkaiColors.success,
    ListStatus.planning => ZenkaiColors.info,
    ListStatus.paused => ZenkaiColors.warning,
    ListStatus.dropped => ZenkaiColors.error,
  };
}

class _StepBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  const _StepBtn({required this.icon, this.onTap, required this.tooltip});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        child: SizedBox(
          width: 40,
          height: 42,
          child: Icon(icon, size: 17, color: onTap != null ? ZenkaiColors.textSecondary : ZenkaiColors.textTertiary),
        ),
      ),
    );
  }
}

class _EpisodesSection extends StatelessWidget {
  final Anime anime;
  final WatchProgress? local;
  final AsyncValue<EpisodeCatalog?> catalogAsync;
  final int chunk;
  final int chunkSize;
  final bool newestFirst;
  final bool unwatchedOnly;
  final bool compact;
  final bool Function(EpisodeInfo) isWatched;
  final double Function(EpisodeInfo) episodeProgress;
  final ValueChanged<int> onChunk;
  final VoidCallback onToggleSort;
  final VoidCallback onToggleUnwatched;
  final VoidCallback onRetry;
  final ValueChanged<EpisodeInfo> onPlay;

  const _EpisodesSection({
    required this.anime,
    required this.local,
    required this.catalogAsync,
    required this.chunk,
    required this.chunkSize,
    required this.newestFirst,
    required this.unwatchedOnly,
    required this.compact,
    required this.isWatched,
    required this.episodeProgress,
    required this.onChunk,
    required this.onToggleSort,
    required this.onToggleUnwatched,
    required this.onRetry,
    required this.onPlay,
  });

  List<EpisodeInfo> _episodes(EpisodeCatalog? catalog, String audio) {
    if (catalog == null) return const [];
    return audio == 'dub' ? catalog.dub : catalog.sub;
  }

  @override
  Widget build(BuildContext context) {
    return catalogAsync.safeWhen(
      loading: () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Episodes',
            subtitle: 'Fetching from AniBridge...',
            compact: compact,
          ),
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SkeletonBox(width: compact ? 112 : 156, height: compact ? 63 : 88, radius: 6),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        SkeletonBox(height: 13, radius: 4),
                        SizedBox(height: 8),
                        SkeletonBox(width: 180, height: 11, radius: 4),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      error: (e, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: 'Episodes', compact: compact),
          ZenkaiStatePanel(
            card: true,
            isError: true,
            icon: Icons.cloud_off_outlined,
            title: 'Episode information unavailable',
            description: e.toString().replaceFirst('AniBridgeException: ', ''),
            actions: [ZenkaiButton(label: 'Retry', variant: ZenkaiButtonVariant.accent, onPressed: onRetry)],
          ),
        ],
      ),
      data: (catalog) {
        final sub = _episodes(catalog, 'sub');
        final dub = _episodes(catalog, 'dub');
        final useDub = sub.isEmpty && dub.isNotEmpty;
        final all = useDub ? dub : sub;
        if (all.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(title: 'Episodes', subtitle: '0 indexed via AniBridge', compact: compact),
              ZenkaiStatePanel(
                card: true,
                icon: Icons.video_library_outlined,
                title: 'Episode information unavailable',
                description: 'AniBridge could not find matched episodes for this title on the active provider.',
                actions: [ZenkaiButton(label: 'Retry Mapping', onPressed: onRetry)],
              ),
            ],
          );
        }

        final filtered = all.where((ep) => !unwatchedOnly || !isWatched(ep)).toList();
        final sorted = newestFirst ? filtered.reversed.toList() : filtered;
        final chunkCount = (sorted.length / chunkSize).ceil();
        final safeChunk = chunk.clamp(0, chunkCount - 1);
        final start = safeChunk * chunkSize;
        final end = (start + chunkSize > sorted.length) ? sorted.length : start + chunkSize;
        final pageItems = sorted.sublist(start, end);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Episodes',
              subtitle: '${all.length} indexed via AniBridge${useDub ? ' • English Dub' : ''}',
              compact: compact,
            ),
            if (!compact)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    if (chunkCount > 1)
                      for (var c = 0; c < chunkCount && c < 8; c++)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ZenkaiChip(
                            label: '${c * chunkSize + 1}–${((c + 1) * chunkSize > sorted.length) ? sorted.length : (c + 1) * chunkSize}',
                            height: 28,
                            selected: c == safeChunk,
                            onTap: () => onChunk(c),
                          ),
                        ),
                    const Spacer(),
                    ZenkaiChip(label: unwatchedOnly ? 'Unwatched' : 'All episodes', height: 28, selected: unwatchedOnly, onTap: onToggleUnwatched),
                    const SizedBox(width: 8),
                    ZenkaiChip(label: newestFirst ? 'Sort: Newest' : 'Sort: Oldest', height: 28, icon: Icons.swap_vert_rounded, onTap: onToggleSort),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    if (chunkCount > 1)
                      for (var c = 0; c < chunkCount && c < 5; c++)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ZenkaiChip(
                            label: '${c * chunkSize + 1}–${((c + 1) * chunkSize > sorted.length) ? sorted.length : (c + 1) * chunkSize}',
                            height: 30,
                            selected: c == safeChunk,
                            onTap: () => onChunk(c),
                          ),
                        ),
                    const Spacer(),
                    ZenkaiChip(
                      label: newestFirst ? 'Newest' : 'Oldest',
                      height: 30,
                      icon: Icons.swap_vert_rounded,
                      onTap: onToggleSort,
                    ),
                  ],
                ),
              ),
            if (pageItems.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'All episodes in this list are marked as watched.',
                  style: ZText.meta,
                ),
              )
            else
              Column(
                children: [
                  for (final ep in pageItems)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: EpisodeCard(
                        key: ValueKey('${ep.provider}-${ep.audio}-${ep.number}'),
                        number: ep.number,
                        title: ep.title,
                        description: ep.description ?? 'No synopsis available',
                        imageUrl: ep.image,
                        durationLabel: _durationLabel(ep),
                        watched: isWatched(ep),
                        progress: episodeProgress(ep),
                        mobile: compact,
                        onTap: () => onPlay(ep),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  String? _durationLabel(EpisodeInfo ep) {
    if (ep.durationSeconds != null && ep.durationSeconds! > 0) {
      final mins = (ep.durationSeconds! / 60).round();
      return '${mins < 1 ? 1 : mins}m';
    }
    if (anime.duration != null) return '${anime.duration}m';
    return null;
  }
}

class _MetaRail extends StatelessWidget {
  final Anime anime;
  final AsyncValue<EpisodeCatalog?> catalogAsync;
  const _MetaRail({required this.anime, required this.catalogAsync});

  @override
  Widget build(BuildContext context) {
    String bridgeLabel;
    Color bridgeColor;
    String audioLabel;
    final catalog = catalogAsync.value;
    if (catalogAsync.isLoading) {
      bridgeLabel = 'Checking...';
      bridgeColor = ZenkaiColors.textSecondary;
      audioLabel = 'Checking...';
    } else if (catalog != null && !catalog.isEmpty) {
      bridgeLabel = 'Matched • ${catalog.provider}';
      bridgeColor = ZenkaiColors.success;
      final parts = <String>[];
      if (catalog.sub.isNotEmpty) parts.add('Sub');
      if (catalog.dub.isNotEmpty) parts.add('Dub');
      audioLabel = parts.join(' / ');
    } else if (catalogAsync.hasError || catalog == null) {
      bridgeLabel = catalogAsync.hasError ? 'Backend unreachable' : 'Unmatched';
      bridgeColor = ZenkaiColors.error;
      audioLabel = 'Unavailable';
    } else {
      bridgeLabel = 'Unmatched';
      bridgeColor = ZenkaiColors.error;
      audioLabel = 'Unavailable';
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ZenkaiColors.surfaceCard,
        borderRadius: BorderRadius.circular(ZenkaiRadii.lg),
        border: Border.all(color: ZenkaiColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Information', style: ZText.h3().copyWith(fontSize: 15)),
          ),
          _MetaRow('Format', anime.formatLabel),
          _MetaRow('Status', anime.statusLabel),
          _MetaRow('Season', anime.seasonLabel.isEmpty ? 'Unknown' : anime.seasonLabel),
          _MetaRow('Studio', anime.studio ?? 'Unknown'),
          _MetaRow('Genres', anime.genres.isEmpty ? '—' : anime.genres.take(3).join(', ')),
          _MetaRow('AniBridge', bridgeLabel, valueColor: bridgeColor),
          _MetaRow('Audio', audioLabel, isLast: true),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool isLast;
  const _MetaRow(this.label, this.value, {this.valueColor, this.isLast = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Container(
        padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
        decoration: BoxDecoration(
          border: isLast ? null : const Border(bottom: BorderSide(color: ZenkaiColors.borderSubtle)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textSecondary)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: ZText.sans,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: valueColor ?? ZenkaiColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RelatedList extends StatelessWidget {
  final List<RelatedAnime> relations;
  final ValueChanged<int> onTap;
  const _RelatedList({required this.relations, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('Related Anime', style: ZText.h3().copyWith(fontSize: 15)),
        ),
        for (final r in relations.take(5))
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(r.anime.id),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(width: 56, height: 84, child: ZenkaiImage(url: r.anime.coverUrl, cacheWidth: 160)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(r.relationType, style: ZText.overline.copyWith(fontSize: 10.5)),
                        const SizedBox(height: 3),
                        Text(
                          r.anime.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ZText.cardTitle(compact: true),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Recommendations extends StatelessWidget {
  final List<Anime> items;
  final ValueChanged<int> onTap;
  const _Recommendations({required this.items, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'More Like This', subtitle: 'From AniList recommendations'),
          SizedBox(
            height: 270,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 16),
              itemBuilder: (context, i) => SizedBox(
                width: 150,
                child: PosterCard(
                  anime: items[i],
                  onTap: () => onTap(items[i].id),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsSkeleton extends StatelessWidget {
  final bool compact;
  final VoidCallback onBack;
  const _DetailsSkeleton({required this.compact, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              SkeletonBox(width: double.infinity, height: compact ? 220 : 320, radius: 0),
              Positioned(
                top: compact ? 14 : 20,
                left: compact ? 14 : 32,
                child: ZenkaiButton(
                  label: 'Back',
                  icon: Icons.arrow_back_rounded,
                  height: 36,
                  onPressed: onBack,
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(compact ? 16 : 32, compact ? 16 : 0, compact ? 16 : 32, 40),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: compact ? 108 : 210, height: compact ? 162 : 315),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      SkeletonBox(width: 200, height: 12, radius: 4),
                      SizedBox(height: 12),
                      SkeletonBox(height: 30, radius: 4),
                      SizedBox(height: 12),
                      SkeletonBox(width: 250, height: 14, radius: 4),
                      SizedBox(height: 18),
                      SkeletonBox(height: 44, width: 340, radius: 8),
                      SizedBox(height: 16),
                      SkeletonBox(height: 80, radius: 8),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
