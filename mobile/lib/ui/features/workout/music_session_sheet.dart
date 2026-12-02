import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/music_player_service.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';

class MusicSessionCard extends ConsumerWidget {
  const MusicSessionCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final music = ref.watch(musicSessionProvider);
    final notifier = ref.read(musicSessionProvider.notifier);
    final track = music.currentTrack;

    final activeAccent =
        music.isPlaying ? FitTokens.electricLime : FitTokens.softViolet;

    return GlassCard(
      tintColor: activeAccent,
      accentBorder: activeAccent.withValues(alpha: 0.45),
      padding: EdgeInsets.all(compact ? FitTokens.s12 : FitTokens.s16),
      onTap: () => showMusicSessionSheet(context),
      child: Row(
        children: [
          _AnimatedEqBadge(isPlaying: music.isPlaying),
          const SizedBox(width: FitTokens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        track.title,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: FitTokens.electricLime.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(FitTokens.rPill),
                      ),
                      child: Text(
                        '${track.bpm} BPM',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: FitTokens.electricLime,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  music.mappedReason ?? '${track.mood} • ${track.phase.toUpperCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Previous',
            icon: const Icon(Icons.skip_previous_rounded),
            onPressed: notifier.previousTrack,
          ),
          IconButton.filled(
            tooltip: music.isPlaying ? 'Pause' : 'Play',
            icon: Icon(
              music.isPlaying
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
            ),
            onPressed: notifier.togglePlayPause,
          ),
          IconButton(
            tooltip: 'Next',
            icon: const Icon(Icons.skip_next_rounded),
            onPressed: notifier.nextTrack,
          ),
        ],
      ),
    );
  }
}

Future<void> showMusicSessionSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _MusicSessionSheet(),
  );
}

class _MusicSessionSheet extends ConsumerWidget {
  const _MusicSessionSheet();

  Future<void> _addCustomStreamDialog(
      BuildContext context, MusicSessionNotifier notifier) async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Play Custom Audio Stream'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Track Name'),
            ),
            const SizedBox(height: FitTokens.s12),
            TextField(
              controller: urlCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Audio URL (MP3 / AAC / WAV)',
                hintText: 'https://...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final u = urlCtrl.text.trim();
              if (u.startsWith('http://') || u.startsWith('https://')) {
                await notifier.addAndPlayCustomUrl(titleCtrl.text.trim(), u);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Play Now'),
          ),
        ],
      ),
    );
    titleCtrl.dispose();
    urlCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final music = ref.watch(musicSessionProvider);
    final notifier = ref.read(musicSessionProvider.notifier);

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (context, scrollCtrl) => GlassCard(
        useBlur: true,
        tintColor: FitTokens.softViolet,
        blurSigma: 14,
        accentBorder: FitTokens.softViolet.withValues(alpha: 0.35),
        borderRadius: FitTokens.r24,
        padding: const EdgeInsets.all(FitTokens.s20),
        child: ListView(
          controller: scrollCtrl,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: FitTokens.s16),
            Row(
              children: [
                _AnimatedEqBadge(isPlaying: music.isPlaying, size: 48),
                const SizedBox(width: FitTokens.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Workout Music Session',
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(
                        '${music.currentTrack.title} • ${music.currentTrack.bpm} BPM',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Add Custom Stream URL',
                  icon: const Icon(Icons.add_link_rounded),
                  onPressed: () => _addCustomStreamDialog(context, notifier),
                ),
              ],
            ),
            const SizedBox(height: FitTokens.s12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Auto-Map Song to Workout Phase'),
              subtitle: const Text(
                  'Automatically switches BPM across Warm-Up, Strength, Cardio & Cool-Down'),
              value: music.autoMapEnabled,
              onChanged: notifier.setAutoMap,
            ),
            Row(
              children: [
                const Icon(Icons.volume_down_rounded, size: 20),
                Expanded(
                  child: Slider(
                    value: music.volume,
                    onChanged: notifier.setVolume,
                  ),
                ),
                const Icon(Icons.volume_up_rounded, size: 20),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.outlined(
                  iconSize: 28,
                  onPressed: notifier.previousTrack,
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
                const SizedBox(width: FitTokens.s16),
                FilledButton.icon(
                  onPressed: notifier.togglePlayPause,
                  icon: Icon(music.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded),
                  label: Text(music.isPlaying ? 'Pause' : 'Play Session'),
                ),
                const SizedBox(width: FitTokens.s16),
                IconButton.outlined(
                  iconSize: 28,
                  onPressed: notifier.nextTrack,
                  icon: const Icon(Icons.skip_next_rounded),
                ),
              ],
            ),
            if (music.error != null) ...[
              const SizedBox(height: FitTokens.s8),
              Text(music.error!,
                  style: const TextStyle(color: FitTokens.coralAlert)),
            ],
            const Divider(height: 28),
            Text('Auto-Mapped Workout Soundtracks',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: FitTokens.s8),
            ...music.tracks.map((t) {
              final selected = t.id == music.currentTrack.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  accentBorder: selected
                      ? FitTokens.electricLime.withValues(alpha: 0.7)
                      : null,
                  onTap: () => notifier.playTrack(t),
                  child: Row(
                    children: [
                      Icon(
                        selected && music.isPlaying
                            ? Icons.equalizer_rounded
                            : Icons.music_note_rounded,
                        color: selected
                            ? FitTokens.electricLime
                            : FitTokens.softViolet,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title,
                                style: Theme.of(context).textTheme.titleMedium),
                            Text(
                              '${t.phase.toUpperCase()} • ${t.bpm} BPM • ${t.mood}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        const Icon(Icons.volume_up_rounded,
                            color: FitTokens.electricLime, size: 18),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _AnimatedEqBadge extends StatefulWidget {
  const _AnimatedEqBadge({required this.isPlaying, this.size = 42});
  final bool isPlaying;
  final double size;

  @override
  State<_AnimatedEqBadge> createState() => _AnimatedEqBadgeState();
}

class _AnimatedEqBadgeState extends State<_AnimatedEqBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.isPlaying) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _AnimatedEqBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!widget.isPlaying && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [FitTokens.softViolet, FitTokens.electricLime],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(FitTokens.r12),
        ),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, _) {
            final v = widget.isPlaying ? _ctrl.value : 0.25;
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _bar(8 + 10 * v),
                const SizedBox(width: 3),
                _bar(16 - 8 * v),
                const SizedBox(width: 3),
                _bar(10 + 9 * v),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _bar(double h) => Container(
        width: 3.5,
        height: h,
        decoration: BoxDecoration(
          color: FitTokens.darkBg,
          borderRadius: BorderRadius.circular(4),
        ),
      );
}
