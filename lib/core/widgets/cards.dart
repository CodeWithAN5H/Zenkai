import 'package:flutter/material.dart';

import '../../data/models/models.dart';
import '../theme/zenkai_theme.dart';
import 'common.dart';

// ---------------------------------------------------------------------------
// Section header
// ---------------------------------------------------------------------------

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? linkLabel;
  final VoidCallback? onLinkTap;
  final bool compact;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.linkLabel,
    this.onLinkTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 10 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.h2(compact: compact),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: ZText.sans,
                        fontSize: 12.5,
                        color: ZenkaiColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (linkLabel != null && onLinkTap != null)
            _SectionLink(label: linkLabel!, onTap: onLinkTap!),
        ],
      ),
    );
  }
}

class _SectionLink extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  const _SectionLink({required this.label, required this.onTap});

  @override
  State<_SectionLink> createState() => _SectionLinkState();
}

class _SectionLinkState extends State<_SectionLink> {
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
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Text(
            widget.label,
            style: TextStyle(
              fontFamily: ZText.sans,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: _hovered ? ZenkaiColors.textPrimary : ZenkaiColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Poster card
// ---------------------------------------------------------------------------

class PosterCard extends StatefulWidget {
  final Anime anime;
  final VoidCallback onTap;
  final VoidCallback? onPlay;
  final int? rank;
  final String? badgeText;
  final bool showProgress;
  final double? progressOverride;
  final bool compact;
  final Widget? footer;
  final bool heroTagEnabled;

  const PosterCard({
    super.key,
    required this.anime,
    required this.onTap,
    this.onPlay,
    this.rank,
    this.badgeText,
    this.showProgress = false,
    this.progressOverride,
    this.compact = false,
    this.footer,
    this.heroTagEnabled = false,
  });

  @override
  State<PosterCard> createState() => _PosterCardState();
}

class _PosterCardState extends State<PosterCard> {
  bool _hovered = false;
  bool _pressed = false;

  double get _progress {
    if (widget.progressOverride != null) return widget.progressOverride!;
    final entry = widget.anime.listEntry;
    final total = widget.anime.episodes;
    if (entry == null || total == null || total <= 0) return 0;
    return (entry.progress / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.anime;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final p = _progress;

    final badge = widget.rank != null
        ? _RankBadge(rank: widget.rank!)
        : (widget.badgeText != null
            ? MonoBadge(widget.badgeText!)
            : (a.isAiring
                ? const MonoBadge('AIRING')
                : (a.format != null ? MonoBadge(a.formatLabel.toUpperCase()) : null)));

    final frame = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed && !reduce ? 0.98 : 1.0,
          duration: Duration(milliseconds: reduce ? 0 : 90),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 2 / 3,
                child: AnimatedContainer(
                  duration: Duration(milliseconds: reduce ? 0 : 200),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(ZenkaiRadii.md),
                    border: Border.all(
                      color: _hovered ? ZenkaiColors.borderStrong : ZenkaiColors.borderSubtle,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedScale(
                        scale: _hovered && !reduce ? 1.03 : 1.0,
                        duration: const Duration(milliseconds: 220),
                        curve: const Cubic(0.2, 0.8, 0.2, 1),
                        child: ZenkaiImage(
                          url: a.coverUrl,
                          cacheWidth: 400,
                          fallbackLabel: null,
                          fallbackMarkSize: widget.compact ? 26 : 36,
                        ),
                      ),
                      if (badge != null)
                        Positioned(top: 8, left: 8, child: badge),
                      if (a.isAdult)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: MonoBadge('18+', color: Colors.white, background: const Color(0xD9C0392B)),
                        ),
                      if (widget.onPlay != null)
                        Positioned(
                          right: 10,
                          bottom: 12,
                          child: IgnorePointer(
                            ignoring: !_hovered,
                            child: AnimatedOpacity(
                              opacity: _hovered ? 1 : 0,
                              duration: Duration(milliseconds: reduce ? 0 : 180),
                              child: AnimatedSlide(
                                offset: _hovered ? Offset.zero : const Offset(0, 0.15),
                                duration: Duration(milliseconds: reduce ? 0 : 180),
                                child: _PlayFab(
                                  tooltip: 'Play ${a.title}',
                                  onTap: widget.onPlay!,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (widget.showProgress && p > 0)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: ZenkaiProgressBar(value: p),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                a.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ZText.cardTitle(compact: widget.compact),
              ),
              const SizedBox(height: 3),
              if (widget.footer != null)
                widget.footer!
              else
                Text(
                  [
                    a.formatLabel,
                    if (a.seasonYear != null) '${a.seasonYear}',
                    if (a.score != null) '★ ${a.scoreLabel}',
                  ].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZText.meta.copyWith(fontSize: widget.compact ? 11.5 : 12.5),
                ),
            ],
          ),
        ),
      ),
    );

    return widget.heroTagEnabled
        ? Hero(tag: 'poster-${a.id}', child: frame)
        : frame;
  }
}

class _RankBadge extends StatelessWidget {
  final int rank;
  const _RankBadge({required this.rank});

  @override
  Widget build(BuildContext context) {
    final top3 = rank <= 3;
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: const Color(0xE00B0C0F),
        borderRadius: BorderRadius.circular(ZenkaiRadii.xs),
        border: Border.all(color: top3 ? ZenkaiColors.accentBorder : ZenkaiColors.borderDefault),
      ),
      alignment: Alignment.center,
      child: Text(
        rank.toString().padLeft(2, '0'),
        style: ZText.monoStyle.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: top3 ? ZenkaiColors.accentText : ZenkaiColors.textPrimary,
        ),
      ),
    );
  }
}

class _PlayFab extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;
  const _PlayFab({required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: ZenkaiColors.accentPrimary,
        shape: const CircleBorder(),
        elevation: 4,
        shadowColor: const Color(0x73000000),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox(
            width: 36,
            height: 36,
            child: Icon(Icons.play_arrow_rounded, size: 22, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Landscape card (Continue Watching)
// ---------------------------------------------------------------------------

class LandscapeCard extends StatefulWidget {
  final String title;
  final String? imageUrl;
  final double progress; // 0..1
  final String timeLeftLabel;
  final String episodeLabel;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final bool compact;
  final bool showRemove;

  const LandscapeCard({
    super.key,
    required this.title,
    this.imageUrl,
    required this.progress,
    required this.timeLeftLabel,
    required this.episodeLabel,
    required this.onTap,
    this.onRemove,
    this.compact = false,
    this.showRemove = false,
  });

  @override
  State<LandscapeCard> createState() => _LandscapeCardState();
}

class _LandscapeCardState extends State<LandscapeCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: AnimatedContainer(
                duration: Duration(milliseconds: reduce ? 0 : 200),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(ZenkaiRadii.md),
                  border: Border.all(
                    color: _hovered ? ZenkaiColors.borderStrong : ZenkaiColors.borderSubtle,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: _hovered && !reduce ? 1.03 : 1.0,
                      duration: const Duration(milliseconds: 220),
                      curve: const Cubic(0.2, 0.8, 0.2, 1),
                      child: ZenkaiImage(url: widget.imageUrl, cacheWidth: 600, fallbackLabel: 'Preview unavailable'),
                    ),
                    // Center play affordance on hover.
                    AnimatedOpacity(
                      opacity: _hovered ? 1 : 0,
                      duration: Duration(milliseconds: reduce ? 0 : 180),
                      child: Container(
                        color: const Color(0x470B0C0F),
                        alignment: Alignment.center,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(color: Color(0xF0F4F5F7), shape: BoxShape.circle),
                          child: const Icon(Icons.play_arrow_rounded, color: ZenkaiColors.textOnLightCta, size: 26),
                        ),
                      ),
                    ),
                    if (widget.timeLeftLabel.isNotEmpty)
                      Positioned(
                        right: 8,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xDB0B0C0F),
                            borderRadius: BorderRadius.circular(ZenkaiRadii.xs),
                          ),
                          child: Text(
                            widget.timeLeftLabel,
                            style: ZText.monoStyle.copyWith(fontSize: 11, color: ZenkaiColors.textPrimary),
                          ),
                        ),
                      ),
                    if (widget.progress > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: ZenkaiProgressBar(value: widget.progress),
                      ),
                    if (widget.onRemove != null)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: AnimatedOpacity(
                          opacity: _hovered || widget.showRemove ? 1 : 0,
                          duration: Duration(milliseconds: reduce ? 0 : 160),
                          child: Tooltip(
                            message: 'Remove from history',
                            child: Material(
                              color: const Color(0xD90B0C0F),
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: widget.onRemove,
                                child: const SizedBox(
                                  width: 30,
                                  height: 30,
                                  child: Icon(Icons.close, size: 16, color: ZenkaiColors.textPrimary),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ZText.cardTitle(compact: widget.compact),
            ),
            const SizedBox(height: 3),
            Text(
              widget.episodeLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ZText.monoStyle.copyWith(fontSize: widget.compact ? 11 : 12, color: ZenkaiColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Episode card
// ---------------------------------------------------------------------------

class EpisodeCard extends StatefulWidget {
  final int number;
  final String title;
  final String? description;
  final String? imageUrl;
  final String? durationLabel;
  final bool watched;
  final double progress;
  final bool active;
  final bool compact; // watch drawer row
  final bool mobile; // mobile full width row, no description
  final VoidCallback onTap;

  const EpisodeCard({
    super.key,
    required this.number,
    required this.title,
    this.description,
    this.imageUrl,
    this.durationLabel,
    this.watched = false,
    this.progress = 0,
    this.active = false,
    this.compact = false,
    this.mobile = false,
    required this.onTap,
  });

  @override
  State<EpisodeCard> createState() => _EpisodeCardState();
}

class _EpisodeCardState extends State<EpisodeCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final active = widget.active;

    if (widget.compact) {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: Duration(milliseconds: reduce ? 0 : 140),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: active
                  ? ZenkaiColors.accentSubtle
                  : _hovered
                      ? ZenkaiColors.surfaceElevated
                      : ZenkaiColors.surfaceCard,
              borderRadius: BorderRadius.circular(ZenkaiRadii.md),
              border: Border.all(color: active ? ZenkaiColors.accentBorder : Colors.transparent),
            ),
            child: Row(
              children: [
                _EpThumb(
                  imageUrl: widget.imageUrl,
                  number: widget.number,
                  width: 98,
                  radius: 4,
                  progress: widget.progress,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        active
                            ? 'EP ${formatEpisodeNumber(widget.number)} • PLAYING'
                            : 'EP ${formatEpisodeNumber(widget.number)}',
                        style: ZText.monoStyle.copyWith(
                          fontSize: 11,
                          color: active ? ZenkaiColors.accentText : ZenkaiColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ZText.cardTitle(compact: true).copyWith(color: ZenkaiColors.textPrimary),
                      ),
                      if (widget.durationLabel != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.durationLabel!,
                          style: ZText.monoStyle.copyWith(fontSize: 11, color: ZenkaiColors.textTertiary),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (widget.mobile) {
      return GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: active ? ZenkaiColors.accentSubtle : ZenkaiColors.surfaceCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: active ? ZenkaiColors.accentBorder : ZenkaiColors.borderSubtle),
          ),
          child: Row(
            children: [
              _EpThumb(
                imageUrl: widget.imageUrl,
                number: widget.number,
                width: 112,
                radius: 6,
                progress: widget.progress,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'EP ${formatEpisodeNumber(widget.number)}${widget.durationLabel != null ? ' • ${widget.durationLabel}' : ''}',
                      style: ZText.monoStyle.copyWith(fontSize: 11, color: ZenkaiColors.accentText),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: ZText.sans,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: ZenkaiColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.watched)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(Icons.check_circle, size: 18, color: ZenkaiColors.success),
                ),
            ],
          ),
        ),
      );
    }

    // Desktop full row (Anime Details).
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: Duration(milliseconds: reduce ? 0 : 140),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: active
                ? ZenkaiColors.accentSubtle
                : _hovered
                    ? ZenkaiColors.surfaceElevated
                    : ZenkaiColors.surfaceCard,
            borderRadius: BorderRadius.circular(ZenkaiRadii.md),
            border: Border.all(
              color: active
                  ? ZenkaiColors.accentBorder
                  : _hovered
                      ? ZenkaiColors.borderDefault
                      : ZenkaiColors.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              _EpThumb(
                imageUrl: widget.imageUrl,
                number: widget.number,
                width: 156,
                radius: 6,
                progress: widget.progress,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Text(
                          'EP ${formatEpisodeNumber(widget.number)}',
                          style: ZText.monoStyle.copyWith(fontSize: 12, color: ZenkaiColors.accentText),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: ZText.sans,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: ZenkaiColors.textPrimary,
                            ),
                          ),
                        ),
                        if (widget.watched) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                            decoration: BoxDecoration(
                              color: ZenkaiColors.successBg,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'Watched',
                              style: TextStyle(fontFamily: ZText.sans, fontSize: 11, color: ZenkaiColors.success),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (widget.description != null && widget.description!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: ZText.sans,
                          fontSize: 13,
                          color: ZenkaiColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.durationLabel != null) ...[
                const SizedBox(width: 12),
                Text(
                  widget.durationLabel!,
                  style: ZText.monoStyle.copyWith(fontSize: 12, color: ZenkaiColors.textTertiary),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EpThumb extends StatelessWidget {
  final String? imageUrl;
  final int number;
  final double width;
  final double radius;
  final double progress;

  const _EpThumb({
    required this.imageUrl,
    required this.number,
    required this.width,
    required this.radius,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imageUrl != null && imageUrl!.isNotEmpty)
                ZenkaiImage(url: imageUrl, cacheWidth: 400)
              else
                Container(
                  color: const Color(0xFF0E1016),
                  alignment: Alignment.center,
                  child: Text(
                    'EP ${formatEpisodeNumber(number)}',
                    style: ZText.monoStyle.copyWith(fontSize: 12, color: ZenkaiColors.textTertiary),
                  ),
                ),
              if (progress > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ZenkaiProgressBar(value: progress),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hero banner
// ---------------------------------------------------------------------------

class HeroBanner extends StatefulWidget {
  final List<Anime> slides;
  final String seasonLabel;
  final bool compact;
  final void Function(Anime anime, int episode) onWatch;
  final void Function(Anime anime) onDetails;
  final int Function(Anime anime) resumeEpisode;

  const HeroBanner({
    super.key,
    required this.slides,
    required this.seasonLabel,
    required this.compact,
    required this.onWatch,
    required this.onDetails,
    required this.resumeEpisode,
  });

  @override
  State<HeroBanner> createState() => _HeroBannerState();
}

class _HeroBannerState extends State<HeroBanner> {
  late final PageController _controller = PageController();
  int _index = 0;
  bool _hovered = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (widget.slides.isEmpty) return;
    final next = (_index + 1) % widget.slides.length;
    _controller.animateToPage(
      next,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutQuart,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.slides.isEmpty) return const SizedBox.shrink();
    final height = widget.compact ? 330.0 : 440.0;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(ZenkaiRadii.lg),
          border: Border.all(color: ZenkaiColors.borderSubtle),
          color: ZenkaiColors.surfaceCard,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: widget.slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) => _HeroSlide(
                anime: widget.slides[i],
                eyebrow: i == 0
                    ? 'FEATURED • ${widget.seasonLabel.toUpperCase()}'
                    : (i == 1 ? "EDITORS' PICK • ${widget.seasonLabel.toUpperCase()}" : 'TRENDING • ${widget.seasonLabel.toUpperCase()}'),
                compact: widget.compact,
                resumeEpisode: widget.resumeEpisode(widget.slides[i]),
                onWatch: () => widget.onWatch(widget.slides[i], widget.resumeEpisode(widget.slides[i])),
                onDetails: () => widget.onDetails(widget.slides[i]),
              ),
            ),
            if (!widget.compact)
              Positioned(
                right: 28,
                bottom: 28,
                child: Row(
                  children: [
                    Row(
                      children: List.generate(widget.slides.length, (i) {
                        final active = i == _index;
                        return GestureDetector(
                          onTap: () => _controller.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutQuart,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.only(left: 6),
                            width: active ? 28 : 14,
                            height: 3,
                            decoration: BoxDecoration(
                              color: active ? ZenkaiColors.accentPrimary : const Color(0x47FFFFFF),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(width: 12),
                    AnimatedOpacity(
                      opacity: _hovered ? 1 : 0.85,
                      duration: const Duration(milliseconds: 160),
                      child: _RoundControl(
                        icon: Icons.chevron_right,
                        size: 34,
                        onTap: _next,
                        tooltip: 'Next featured',
                      ),
                    ),
                  ],
                ),
              )
            else
              Positioned(
                right: 14,
                bottom: 14,
                child: Row(
                  children: List.generate(widget.slides.length, (i) {
                    final active = i == _index;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(left: 5),
                      width: active ? 18 : 6,
                      height: 3,
                      decoration: BoxDecoration(
                        color: active ? ZenkaiColors.accentPrimary : const Color(0x5CFFFFFF),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeroSlide extends StatelessWidget {
  final Anime anime;
  final String eyebrow;
  final bool compact;
  final int resumeEpisode;
  final VoidCallback onWatch;
  final VoidCallback onDetails;

  const _HeroSlide({
    required this.anime,
    required this.eyebrow,
    required this.compact,
    required this.resumeEpisode,
    required this.onWatch,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    final a = anime;
    final meta = [
      a.formatLabel,
      if (a.episodes != null) '${a.episodes} Episodes',
      if (a.genres.isNotEmpty) a.genres.take(2).join(', '),
      if (a.score != null) '★ ${a.scoreLabel}',
    ].join(' • ');

    final image = a.bannerUrl ?? a.coverUrl;
    final synopsis = a.description;

    return Stack(
      fit: StackFit.expand,
      children: [
        ZenkaiImage(url: image, cacheWidth: 1400, fallbackLabel: null, fallbackMarkSize: 64),
        if (!compact)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xF00B0C0F), Color(0xAD0B0C0F), Color(0x240B0C0F)],
                stops: [0.0, 0.46, 1.0],
              ),
            ),
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Color(0xF50B0C0F), Color(0x400B0C0F), Color(0x000B0C0F)],
              stops: [0.0, 0.45, 1.0],
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: compact ? double.infinity : 560),
            child: Padding(
              padding: compact
                  ? const EdgeInsets.all(18)
                  : const EdgeInsets.fromLTRB(42, 40, 42, 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eyebrow,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.overline.copyWith(color: ZenkaiColors.accentText),
                  ),
                  SizedBox(height: compact ? 6 : 10),
                  Text(
                    a.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.hero(compact: compact),
                  ),
                  SizedBox(height: compact ? 5 : 8),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: ZText.sans,
                      fontSize: compact ? 12 : 13.5,
                      fontWeight: FontWeight.w500,
                      color: ZenkaiColors.textSecondary,
                    ),
                  ),
                  if (synopsis != null && !compact) ...[
                    const SizedBox(height: 10),
                    Text(
                      synopsis,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: ZText.sans,
                        fontSize: 14.5,
                        height: 1.55,
                        color: ZenkaiColors.textSynopsis,
                      ),
                    ),
                  ],
                  SizedBox(height: compact ? 12 : 16),
                  Row(
                    children: [
                      if (compact)
                        Expanded(
                          child: ZenkaiButton(
                            label: resumeEpisode > 1 ? 'Resume Ep ${formatEpisodeNumber(resumeEpisode)}' : 'Watch Ep 01',
                            icon: Icons.play_arrow_rounded,
                            variant: ZenkaiButtonVariant.primaryLight,
                            height: 42,
                            expanded: true,
                            onPressed: onWatch,
                          ),
                        )
                      else
                        ZenkaiButton(
                          label: resumeEpisode > 1 ? 'Resume Ep ${formatEpisodeNumber(resumeEpisode)}' : 'Watch Ep 01',
                          icon: Icons.play_arrow_rounded,
                          variant: ZenkaiButtonVariant.primaryLight,
                          height: 40,
                          onPressed: onWatch,
                        ),
                      SizedBox(width: compact ? 8 : 10),
                      ZenkaiButton(
                        label: compact ? 'Details' : 'More Details',
                        variant: ZenkaiButtonVariant.secondary,
                        height: compact ? 42 : 40,
                        onPressed: onDetails,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoundControl extends StatefulWidget {
  final IconData icon;
  final double size;
  final VoidCallback onTap;
  final String tooltip;
  const _RoundControl({required this.icon, required this.size, required this.onTap, this.tooltip = ''});

  @override
  State<_RoundControl> createState() => _RoundControlState();
}

class _RoundControlState extends State<_RoundControl> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: _hovered ? const Color(0xFF2A303D) : const Color(0xCC1B1F28),
              borderRadius: BorderRadius.circular(ZenkaiRadii.md),
              border: Border.all(color: _hovered ? ZenkaiColors.borderStrong : ZenkaiColors.borderDefault),
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 20, color: ZenkaiColors.textPrimary),
          ),
        ),
      ),
    );
  }
}
