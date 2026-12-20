import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/zenkai_theme.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';

class ContinueWatchingScreen extends ConsumerWidget {
  const ContinueWatchingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(continueWatchingProvider);
    final compact = isCompact(context);

    Widget body;
    if (items.isEmpty) {
      body = ZenkaiStatePanel(
        title: 'Nothing in progress yet',
        description: 'Start an episode from Home or Discover and your exact playback timestamp will appear here.',
        iconWidget: const Icon(Icons.movie_filter_outlined, size: 26, color: ZenkaiColors.textSecondary),
        actions: [
          ZenkaiButton(
            label: 'Explore Discover',
            variant: ZenkaiButtonVariant.primaryLight,
            onPressed: () => context.go('/discover'),
          ),
        ],
      );
    } else if (compact) {
      body = _MobileList(items: items);
    } else {
      body = LayoutBuilder(builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1200 ? 3 : 2;
        const gap = 20.0;
        final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: 24,
          children: [
            for (final p in items)
              SizedBox(
                width: width,
                child: LandscapeCard(
                  title: p.title,
                  imageUrl: p.bannerUrl ?? p.coverUrl,
                  progress: p.fraction,
                  timeLeftLabel: p.isFinished ? 'Finished' : '${_minsLeft(p)}m left',
                  episodeLabel: 'EP ${formatEpisodeNumber(p.episode)} • ${p.episodeTitle}',
                  onTap: () => context.go('/watch/${p.animeId}/${p.episode}'),
                  onRemove: () => _remove(ref, context, p),
                ),
              ),
          ],
        );
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (compact)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                _BackButton(onTap: () => context.go('/')),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Continue Watching',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.h1(compact: true),
                  ),
                ),
                if (items.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${items.length} ${items.length == 1 ? 'title' : 'titles'}',
                    style: ZText.meta,
                  ),
                ],
              ],
            ),
          )
        else ...[
          Text('Continue Watching', style: ZText.h1()),
          const SizedBox(height: 6),
          Text(
            items.isEmpty
                ? 'Resume episodes from where you left off.'
                : '${items.length} ${items.length == 1 ? 'title' : 'titles'} in progress • Saved locally, synced to AniList',
            style: ZText.meta,
          ),
          const SizedBox(height: 24),
        ],
        if (compact) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: body) else body,
        if (compact) const SizedBox(height: 24),
      ],
    );
  }

  int _minsLeft(WatchProgress p) {
    final m = (p.remainingMs / 60000).ceil();
    return m < 1 ? 1 : m;
  }

  void _remove(WidgetRef ref, BuildContext context, WatchProgress p) {
    final notifier = ref.read(progressProvider.notifier);
    notifier.remove(p.animeId);
    ZenkaiToast.show(
      context,
      'Removed ${p.title} from Continue Watching',
      actionLabel: 'Undo',
      onAction: () => notifier.restore(p),
    );
  }
}

class _MobileList extends ConsumerWidget {
  final List<WatchProgress> items;
  const _MobileList({required this.items});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        for (final p in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Dismissible(
              key: ValueKey('cw-${p.animeId}'),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 18),
                decoration: BoxDecoration(
                  color: ZenkaiColors.errorBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.delete_outline, color: ZenkaiColors.error),
              ),
              onDismissed: (_) {
                final notifier = ref.read(progressProvider.notifier);
                notifier.remove(p.animeId);
                ZenkaiToast.show(
                  context,
                  'Removed ${p.title}',
                  actionLabel: 'Undo',
                  onAction: () => notifier.restore(p),
                );
              },
              child: _MobileRow(p: p),
            ),
          ),
      ],
    );
  }
}

class _MobileRow extends StatelessWidget {
  final WatchProgress p;
  const _MobileRow({required this.p});

  @override
  Widget build(BuildContext context) {
    final mins = (p.remainingMs / 60000).ceil();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.go('/watch/${p.animeId}/${p.episode}'),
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
              child: SizedBox(
                width: 128,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ZenkaiImage(url: p.bannerUrl ?? p.coverUrl, cacheWidth: 400),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: ZenkaiProgressBar(value: p.fraction),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    p.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.cardTitle(compact: true),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'EP ${formatEpisodeNumber(p.episode)} • ${p.isFinished ? 'Finished' : '${mins < 1 ? 1 : mins}m left'}',
                    style: ZText.monoStyle.copyWith(fontSize: 11.5, color: ZenkaiColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  ZenkaiProgressBar(value: p.fraction),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: ZenkaiColors.accentPrimary,
                shape: BoxShape.circle,
                boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;
  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ZenkaiButton(
      label: '',
      icon: Icons.arrow_back_rounded,
      variant: ZenkaiButtonVariant.icon,
      height: 36,
      onPressed: onTap,
      padding: EdgeInsets.zero,
    );
  }
}
