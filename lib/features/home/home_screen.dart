import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/async_value_x.dart';
import '../../core/theme/zenkai_theme.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  int _resumeEpisode(WidgetRef ref, Anime anime) {
    final progress = ref.watch(progressProvider)[anime.id];
    if (progress == null) return 1;
    if (progress.isFinished) {
      final next = progress.episode + 1;
      if (anime.episodes != null && next > anime.episodes!) return progress.episode;
      return next;
    }
    return progress.episode;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedsAsync = ref.watch(feedsProvider);
    final compact = isCompact(context);
    final continueWatching = ref.watch(continueWatchingProvider);
    return feedsAsync.safeWhen(
      loading: () => _HomeSkeleton(compact: compact),
      error: (e, _) => Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 24 : 48),
        child: ZenkaiStatePanel(
          title: 'Unable to load AniList data',
          description: e.toString().replaceFirst('AniListException: ', ''),
          isError: true,
          icon: Icons.cloud_off_outlined,
          actions: [
            ZenkaiButton(
              label: 'Retry Request',
              variant: ZenkaiButtonVariant.accent,
              onPressed: () => ref.invalidate(feedsProvider),
            ),
            ZenkaiButton(
              label: 'Check Backend Settings',
              onPressed: () => context.go('/settings'),
            ),
          ],
        ),
      ),
      data: (feeds) {
        if (feeds.trending.isEmpty && feeds.hero.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: ZenkaiStatePanel(
              title: 'No feeds available right now',
              description: 'Explore the catalog directly in Discover or verify your AniBridge connection.',
              icon: Icons.play_circle_outline,
              actions: [
                ZenkaiButton(
                  label: 'Open Discover',
                  variant: ZenkaiButtonVariant.primaryLight,
                  onPressed: () => context.go('/discover'),
                ),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (feeds.fromCache) _OfflineStrip(onRetry: () => ref.invalidate(feedsProvider)),
            if (compact)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: HeroBanner(
                  slides: feeds.hero,
                  seasonLabel: feeds.seasonLabel,
                  compact: true,
                  resumeEpisode: (a) => _resumeEpisode(ref, a),
                  onWatch: (a, ep) => context.go('/watch/${a.id}/$ep'),
                  onDetails: (a) => context.go('/anime/${a.id}'),
                ),
              )
            else ...[
              HeroBanner(
                slides: feeds.hero,
                seasonLabel: feeds.seasonLabel,
                compact: false,
                resumeEpisode: (a) => _resumeEpisode(ref, a),
                onWatch: (a, ep) => context.go('/watch/${a.id}/$ep'),
                onDetails: (a) => context.go('/anime/${a.id}'),
              ),
              const SizedBox(height: 34),
            ],
            if (continueWatching.isNotEmpty)
              _ContinueRow(items: continueWatching, compact: compact),
            if (feeds.trending.isNotEmpty)
              _PosterShelf(
                title: 'Trending Now',
                compact: compact,
                linkLabel: compact ? null : 'See All →',
                onLink: () {
                  ref.read(discoverProvider.notifier).applyPreset(mode: 'Trending');
                  context.go('/discover');
                },
                items: [
                  for (var i = 0; i < feeds.trending.length; i++)
                    PosterCard(
                      anime: feeds.trending[i],
                      rank: i + 1,
                      showProgress: true,
                      compact: compact,
                      onTap: () => context.go('/anime/${feeds.trending[i].id}'),
                      onPlay: compact ? null : () => _play(context, ref, feeds.trending[i]),
                    ),
                ],
              ),
            if (feeds.seasonal.isNotEmpty)
              _PosterShelf(
                title: feeds.seasonLabel,
                subtitle: compact ? null : 'Airing this season',
                compact: compact,
                linkLabel: compact ? null : 'Browse Season →',
                onLink: () {
                  ref.read(discoverProvider.notifier).applyPreset(mode: 'This Season');
                  context.go('/discover');
                },
                items: [
                  for (final a in feeds.seasonal)
                    PosterCard(
                      anime: a,
                      showProgress: true,
                      compact: compact,
                      onTap: () => context.go('/anime/${a.id}'),
                      onPlay: compact ? null : () => _play(context, ref, a),
                    ),
                ],
              ),
            if (feeds.popular.isNotEmpty)
              _PosterShelf(
                title: 'Popular All-Time',
                compact: compact,
                linkLabel: compact ? null : 'Explore →',
                onLink: () {
                  ref.read(discoverProvider.notifier).applyPreset(mode: 'Popular');
                  context.go('/discover');
                },
                items: [
                  for (final a in feeds.popular)
                    PosterCard(
                      anime: a,
                      compact: compact,
                      onTap: () => context.go('/anime/${a.id}'),
                      onPlay: compact ? null : () => _play(context, ref, a),
                    ),
                ],
              ),
            if (feeds.recommended.isNotEmpty)
              _PosterShelf(
                title: 'Recommended For You',
                subtitle: compact ? null : 'Based on your Watching list',
                compact: compact,
                items: [
                  for (final a in feeds.recommended)
                    PosterCard(
                      anime: a,
                      compact: compact,
                      onTap: () => context.go('/anime/${a.id}'),
                      onPlay: compact ? null : () => _play(context, ref, a),
                    ),
                ],
              ),
            if (compact) const SizedBox(height: 20),
          ],
        );
      },
    );
  }

  void _play(BuildContext context, WidgetRef ref, Anime anime) {
    final ep = _resumeEpisode(ref, anime);
    context.go('/watch/${anime.id}/$ep');
  }
}

class _OfflineStrip extends StatelessWidget {
  final VoidCallback onRetry;
  const _OfflineStrip({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: ZenkaiColors.errorBg,
        borderRadius: BorderRadius.circular(ZenkaiRadii.md),
        border: Border.all(color: const Color(0x59E55353)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                style: const TextStyle(fontFamily: ZText.sans, fontSize: 13, color: ZenkaiColors.textPrimary),
                children: const [
                  TextSpan(
                    text: 'Showing saved AniList data',
                    style: TextStyle(color: ZenkaiColors.error, fontWeight: FontWeight.w600),
                  ),
                  TextSpan(
                    text: ' — AniList could not be refreshed right now. Streaming needs a network connection.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          ZenkaiButton(label: 'Retry', height: 34, padding: const EdgeInsets.symmetric(horizontal: 12), onPressed: onRetry),
        ],
      ),
    );
  }
}

class _ContinueRow extends ConsumerWidget {
  final List<WatchProgress> items;
  final bool compact;
  const _ContinueRow({required this.items, required this.compact});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cardWidth = compact ? 248.0 : 296.0;
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 6 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 0),
            child: SectionHeader(
              title: 'Continue Watching',
              compact: compact,
              linkLabel: 'View All →',
              onLinkTap: () => context.go('/continue-watching'),
            ),
          ),
          SizedBox(
            height: compact ? 196 : 222,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 0),
              itemCount: items.length,
              separatorBuilder: (_, __) => SizedBox(width: compact ? 12 : 18),
              itemBuilder: (context, i) {
                final p = items[i];
                final mins = (p.remainingMs / 60000).ceil();
                return SizedBox(
                  width: cardWidth,
                  child: LandscapeCard(
                    title: p.title,
                    imageUrl: p.bannerUrl ?? p.coverUrl,
                    progress: p.fraction,
                    timeLeftLabel: p.isFinished ? 'Finished' : '${mins < 1 ? 1 : mins}m left',
                    episodeLabel: 'EP ${formatEpisodeNumber(p.episode)} • ${p.episodeTitle}',
                    compact: compact,
                    onTap: () => context.go('/watch/${p.animeId}/${p.episode}'),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterShelf extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? linkLabel;
  final VoidCallback? onLink;
  final List<Widget> items;
  final bool compact;

  const _PosterShelf({
    required this.title,
    this.subtitle,
    this.linkLabel,
    this.onLink,
    required this.items,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final cardWidth = compact ? 132.0 : 176.0;
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 6 : 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 0),
            child: SectionHeader(
              title: title,
              subtitle: subtitle,
              compact: compact,
              linkLabel: linkLabel,
              onLinkTap: onLink,
            ),
          ),
          SizedBox(
            height: compact ? 264 : 334,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 0),
              itemCount: items.length,
              separatorBuilder: (_, __) => SizedBox(width: compact ? 12 : 18),
              itemBuilder: (context, i) => SizedBox(width: cardWidth, child: items[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  final bool compact;
  const _HomeSkeleton({required this.compact});

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SkeletonBox(height: 320, radius: ZenkaiRadii.lg),
            const SizedBox(height: 20),
            ResponsivePosterGrid(
              children: List.generate(6, (_) => const PosterSkeleton(width: double.infinity)),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SkeletonBox(height: 440, radius: ZenkaiRadii.lg),
        const SizedBox(height: 32),
        const SkeletonBox(width: 200, height: 20, radius: 4),
        const SizedBox(height: 18),
        ResponsivePosterGrid(
          children: List.generate(6, (_) => const PosterSkeleton(width: double.infinity)),
        ),
      ],
    );
  }
}
