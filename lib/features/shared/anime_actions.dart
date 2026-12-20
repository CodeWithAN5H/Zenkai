import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/zenkai_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';

/// Returns [anime] with the freshest list entry from the My Anime cache.
Anime withFreshEntry(WidgetRef ref, Anime anime) {
  final lists = ref.watch(myAnimeProvider).value;
  if (lists != null) {
    for (final list in lists.values) {
      for (final a in list) {
        if (a.id == anime.id) return anime.copyWith(listEntry: a.listEntry);
      }
    }
  }
  return anime;
}

String _cleanError(Object e) {
  final s = e.toString();
  return s.replaceFirst('AniListException: ', '').replaceFirst('Exception: ', '');
}

Future<void> setAnimeStatus(BuildContext context, WidgetRef ref, Anime anime, ListStatus status) async {
  final fresh = withFreshEntry(ref, anime);
  final before = fresh.listEntry?.status;
  try {
    await ref.read(myAnimeProvider.notifier).setStatus(fresh, status);
    if (context.mounted) {
      ZenkaiToast.show(context, 'Moved ${fresh.title} to ${status.label}', actionLabel: before != null ? 'Undo' : null, onAction: before == null ? null : () {
        ref.read(myAnimeProvider.notifier).setStatus(fresh, before);
      });
    }
  } catch (e) {
    if (context.mounted) ZenkaiToast.show(context, _cleanError(e), type: ToastType.error);
  }
}

Future<void> changeAnimeProgress(BuildContext context, WidgetRef ref, Anime anime, int progress, {bool showToast = true}) async {
  final fresh = withFreshEntry(ref, anime);
  final total = fresh.episodes ?? 0;
  final clamped = progress < 0 ? 0 : (total > 0 && progress > total ? total : progress);
  final before = fresh.listEntry?.progress ?? 0;
  try {
    await ref.read(myAnimeProvider.notifier).setProgress(fresh, clamped);
    if (showToast && context.mounted) {
      final suffix = total > 0 ? ' to Ep $clamped/$total' : ' to Ep $clamped';
      ZenkaiToast.show(
        context,
        'Updated ${fresh.title}$suffix on AniList',
        actionLabel: 'Undo',
        onAction: () => ref.read(myAnimeProvider.notifier).setProgress(fresh, before),
      );
    }
  } catch (e) {
    if (context.mounted) ZenkaiToast.show(context, _cleanError(e), type: ToastType.error);
  }
}

Future<void> removeFromList(BuildContext context, WidgetRef ref, Anime anime) async {
  final fresh = withFreshEntry(ref, anime);
  try {
    await ref.read(myAnimeProvider.notifier).remove(fresh);
    if (context.mounted) ZenkaiToast.show(context, 'Removed ${fresh.title} from your list');
  } catch (e) {
    if (context.mounted) ZenkaiToast.show(context, _cleanError(e), type: ToastType.error);
  }
}

/// Fallback sheet prompting the user to connect AniList.
void showConnectAniListSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: ZenkaiColors.surfaceModal,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: const Color(0x38FFFFFF), borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 16),
            Text('Connect AniList', style: ZText.h3()),
            const SizedBox(height: 8),
            const Text(
              'Sign in to your AniList account in Settings to track progress, set statuses, and sync your lists.',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: ZText.sans, fontSize: 13.5, color: ZenkaiColors.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ZenkaiButton(
                    label: 'Not now',
                    expanded: true,
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ZenkaiButton(
                    label: 'Open Settings',
                    variant: ZenkaiButtonVariant.accent,
                    expanded: true,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      context.go('/settings');
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Status / progress editor used on Anime Details (desktop popover and mobile
/// bottom sheet) and My Anime.
Future<void> showAnimeStatusSheet(BuildContext context, WidgetRef ref, Anime anime) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ZenkaiColors.surfaceModal,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    builder: (ctx) => _StatusEditor(anime: anime, hostContext: context, hostRef: ref),
  );
}

class _StatusEditor extends ConsumerStatefulWidget {
  final Anime anime;
  final BuildContext hostContext;
  final WidgetRef hostRef;
  const _StatusEditor({required this.anime, required this.hostContext, required this.hostRef});

  @override
  ConsumerState<_StatusEditor> createState() => _StatusEditorState();
}

class _StatusEditorState extends ConsumerState<_StatusEditor> {
  double? _scoreDraft;

  Future<void> _setStatus(ListStatus s) async {
    Navigator.of(context).pop();
    await setAnimeStatus(widget.hostContext, widget.hostRef, widget.anime, s);
  }

  Future<void> _bump(int delta) async {
    final fresh = withFreshEntry(ref, widget.anime);
    final current = fresh.listEntry?.progress ?? 0;
    Navigator.of(context).pop();
    await changeAnimeProgress(widget.hostContext, widget.hostRef, fresh, current + delta);
  }

  @override
  Widget build(BuildContext context) {
    final fresh = withFreshEntry(ref, widget.anime);
    final entry = fresh.listEntry;
    final current = entry?.status;
    final progress = entry?.progress ?? 0;
    final total = fresh.episodes;
    final score = _scoreDraft ?? (entry?.score ?? 0);
    return SafeArea(
      child: ZenkaiSheetScroll(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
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
            Text('Update AniList', style: ZText.h3()),
            const SizedBox(height: 4),
            Text(
              fresh.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ZText.meta,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in [ListStatus.current, ListStatus.planning, ListStatus.completed, ListStatus.paused, ListStatus.dropped])
                  ZenkaiChip(
                    label: s.label,
                    selected: current == s,
                    height: 36,
                    onTap: () => _setStatus(s),
                  ),
                if (entry != null)
                  ZenkaiChip(
                    label: 'Remove',
                    height: 36,
                    icon: Icons.delete_outline,
                    onTap: () {
                      Navigator.of(context).pop();
                      removeFromList(widget.hostContext, widget.hostRef, fresh);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: ZenkaiColors.surfaceCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ZenkaiColors.borderSubtle),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Episode Progress',
                          style: TextStyle(fontFamily: ZText.sans, fontSize: 14, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          total != null ? '$progress / $total episodes' : '$progress episodes watched',
                          style: ZText.monoStyle.copyWith(fontSize: 12, color: ZenkaiColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  _StepButton(icon: Icons.remove, onTap: progress > 0 ? () => _bump(-1) : null),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      total != null ? '$progress / $total' : '$progress',
                      style: ZText.monoStyle.copyWith(fontSize: 13),
                    ),
                  ),
                  _StepButton(icon: Icons.add, onTap: (total == null || progress < total) ? () => _bump(1) : null),
                ],
              ),
            ),
            if (entry != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text(
                    'Score',
                    style: TextStyle(fontFamily: ZText.sans, fontSize: 13.5, fontWeight: FontWeight.w600, color: ZenkaiColors.textPrimary),
                  ),
                  const Spacer(),
                  Text(score > 0 ? '$score / 100' : 'Not rated', style: ZText.monoStyle.copyWith(fontSize: 12, color: ZenkaiColors.textSecondary)),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: ZenkaiColors.accentPrimary,
                  inactiveTrackColor: ZenkaiColors.surfaceElevated,
                  thumbColor: ZenkaiColors.textPrimary,
                  overlayColor: ZenkaiColors.accentSubtle,
                  trackHeight: 3,
                ),
                child: Slider(
                  min: 0,
                  max: 100,
                  divisions: 20,
                  value: score.clamp(0, 100).toDouble(),
                  onChanged: (v) => setState(() => _scoreDraft = (v / 5).round() * 5.0),
                  onChangeEnd: (v) async {
                    final value = (v / 5).round() * 5;
                    try {
                      await ref.read(myAnimeProvider.notifier).setScore(fresh, value);
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      if (widget.hostContext.mounted) {
                        ZenkaiToast.show(widget.hostContext, 'Rated ${fresh.title} $value / 100');
                      }
                    } catch (e) {
                      if (widget.hostContext.mounted) {
                        ZenkaiToast.show(widget.hostContext, _cleanError(e), type: ToastType.error);
                      }
                    }
                  },
                ),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _StepButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: ZenkaiButton(
        label: '',
        icon: icon,
        variant: ZenkaiButtonVariant.secondary,
        height: 40,
        onPressed: onTap,
        padding: EdgeInsets.zero,
      ),
    );
  }
}

/// Score draft helper kept outside widget rebuilds would be overkill; the
/// slider above commits on release so the displayed value stays authoritative.
int displayScore(ListEntry? e) => e?.score ?? 0;
