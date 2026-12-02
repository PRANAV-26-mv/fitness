import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WorkoutTrack {
  const WorkoutTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.phase,
    required this.intensity,
    required this.bpm,
    required this.mood,
    this.assetPath,
    this.streamUrl,
  });

  final String id;
  final String title;
  final String artist;
  final String phase;
  final String intensity;
  final int bpm;
  final String mood;
  final String? assetPath;
  final String? streamUrl;

  bool get isCustomStream => streamUrl != null && streamUrl!.isNotEmpty;
}

const List<WorkoutTrack> builtInWorkoutTracks = [
  WorkoutTrack(
    id: 'warmup_flow',
    title: 'Sunrise Mobility Flow',
    artist: 'FitLife Sound Lab',
    phase: 'warmup',
    intensity: 'light',
    bpm: 96,
    mood: 'Focused & Fluid',
    assetPath: 'audio/warmup_flow.wav',
  ),
  WorkoutTrack(
    id: 'strength_pulse',
    title: 'Iron Rhythm Pulse',
    artist: 'FitLife Sound Lab',
    phase: 'main',
    intensity: 'moderate',
    bpm: 118,
    mood: 'Steady Power',
    assetPath: 'audio/strength_pulse.wav',
  ),
  WorkoutTrack(
    id: 'cardio_sprint',
    title: 'Electric Lime Sprint',
    artist: 'FitLife Sound Lab',
    phase: 'cardio',
    intensity: 'high',
    bpm: 138,
    mood: 'High Energy',
    assetPath: 'audio/cardio_sprint.wav',
  ),
  WorkoutTrack(
    id: 'cooldown_drift',
    title: 'Twilight Recovery Drift',
    artist: 'FitLife Sound Lab',
    phase: 'cooldown',
    intensity: 'recovery',
    bpm: 72,
    mood: 'Calm & Restorative',
    assetPath: 'audio/cooldown_drift.wav',
  ),
];

class MusicSessionState {
  const MusicSessionState({
    required this.tracks,
    required this.currentTrack,
    this.isPlaying = false,
    this.autoMapEnabled = true,
    this.volume = 0.75,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.mappedReason,
    this.error,
  });

  final List<WorkoutTrack> tracks;
  final WorkoutTrack currentTrack;
  final bool isPlaying;
  final bool autoMapEnabled;
  final double volume;
  final Duration position;
  final Duration duration;
  final String? mappedReason;
  final String? error;

  MusicSessionState copyWith({
    List<WorkoutTrack>? tracks,
    WorkoutTrack? currentTrack,
    bool? isPlaying,
    bool? autoMapEnabled,
    double? volume,
    Duration? position,
    Duration? duration,
    String? mappedReason,
    String? error,
    bool clearError = false,
  }) {
    return MusicSessionState(
      tracks: tracks ?? this.tracks,
      currentTrack: currentTrack ?? this.currentTrack,
      isPlaying: isPlaying ?? this.isPlaying,
      autoMapEnabled: autoMapEnabled ?? this.autoMapEnabled,
      volume: volume ?? this.volume,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      mappedReason: mappedReason ?? this.mappedReason,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class MusicSessionNotifier extends StateNotifier<MusicSessionState> {
  MusicSessionNotifier({bool enableNativeAudio = true})
      : _enableNativeAudio = enableNativeAudio,
        super(
          MusicSessionState(
            tracks: builtInWorkoutTracks,
            currentTrack: builtInWorkoutTracks[1],
            mappedReason: 'Ready • Auto-maps BPM to each workout phase.',
          ),
        );

  final bool _enableNativeAudio;
  AudioPlayer? _player;
  bool _hasStartedOnce = false;

  /// Lazily allocates native AudioPlayer only when playback begins to save idle memory and battery.
  AudioPlayer? _ensurePlayer() {
    if (!_enableNativeAudio) return null;
    if (_player != null) return _player;
    try {
      final p = AudioPlayer()..setPlayerMode(PlayerMode.mediaPlayer);
      p.setReleaseMode(ReleaseMode.loop);
      p.setVolume(state.volume);
      _player = p;
      return p;
    } catch (_) {
      _player = null;
      return null;
    }
  }

  WorkoutTrack mapTrackForWorkout({
    required String phase,
    String intensity = 'moderate',
    String focusArea = '',
  }) {
    final p = phase.toLowerCase();
    final i = intensity.toLowerCase();
    final f = focusArea.toLowerCase();
    if (p == 'warmup' || p == 'mobility') return builtInWorkoutTracks[0];
    if (p == 'cooldown' || p == 'recovery' || i == 'recovery') {
      return builtInWorkoutTracks[3];
    }
    if (p == 'cardio' ||
        i == 'high' ||
        f.contains('metabolic') ||
        f.contains('endurance')) {
      return builtInWorkoutTracks[2];
    }
    return builtInWorkoutTracks[1];
  }

  Future<void> autoMapToPhase({
    required String phase,
    String intensity = 'moderate',
    String focusArea = '',
    bool autoPlay = false,
  }) async {
    if (!state.autoMapEnabled) return;
    final track = mapTrackForWorkout(
      phase: phase,
      intensity: intensity,
      focusArea: focusArea,
    );
    final reason =
        'Auto-mapped to ${track.title} (${track.bpm} BPM) for $phase phase';
    if (track.id == state.currentTrack.id) {
      state = state.copyWith(mappedReason: reason);
      if (autoPlay && !state.isPlaying) {
        await playTrack(track);
      }
      return;
    }
    state = state.copyWith(mappedReason: reason);
    if (autoPlay || state.isPlaying) {
      await playTrack(track);
    } else {
      state = state.copyWith(currentTrack: track);
    }
  }

  Future<void> playTrack(WorkoutTrack track) async {
    state = state.copyWith(
      currentTrack: track,
      isPlaying: true,
      clearError: true,
    );
    final player = _ensurePlayer();
    if (player == null) return;
    try {
      await player.stop();
      if (track.isCustomStream) {
        await player.play(UrlSource(track.streamUrl!));
      } else if (track.assetPath != null) {
        await player.play(AssetSource(track.assetPath!));
      }
      _hasStartedOnce = true;
    } catch (e) {
      state = state.copyWith(
        isPlaying: false,
        error: 'Could not play audio: $e',
      );
    }
  }

  Future<void> togglePlayPause() async {
    if (state.isPlaying) {
      state = state.copyWith(isPlaying: false);
      try {
        await _player?.pause();
      } catch (_) {}
    } else {
      final player = _ensurePlayer();
      if (_hasStartedOnce && player != null) {
        state = state.copyWith(isPlaying: true, clearError: true);
        try {
          await player.resume();
          return;
        } catch (_) {}
      }
      await playTrack(state.currentTrack);
    }
  }

  Future<void> stopPlayback() async {
    state = state.copyWith(isPlaying: false);
    _hasStartedOnce = false;
    try {
      await _player?.stop();
      await _player?.release();
    } catch (_) {}
  }

  Future<void> nextTrack() async {
    final idx =
        state.tracks.indexWhere((t) => t.id == state.currentTrack.id);
    final next = state.tracks[(idx + 1) % state.tracks.length];
    await playTrack(next);
  }

  Future<void> previousTrack() async {
    final idx =
        state.tracks.indexWhere((t) => t.id == state.currentTrack.id);
    final prev =
        state.tracks[(idx - 1 + state.tracks.length) % state.tracks.length];
    await playTrack(prev);
  }

  Future<void> addAndPlayCustomUrl(String title, String url) async {
    final track = WorkoutTrack(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      title: title.isEmpty ? 'Custom Workout Track' : title,
      artist: 'Custom Stream',
      phase: 'main',
      intensity: 'moderate',
      bpm: 120,
      mood: 'Personal Mix',
      streamUrl: url.trim(),
    );
    state = state.copyWith(
      tracks: [...state.tracks, track],
      autoMapEnabled: false,
      mappedReason: 'Playing custom stream track',
    );
    await playTrack(track);
  }

  void setAutoMap(bool enabled) {
    state = state.copyWith(autoMapEnabled: enabled);
  }

  Future<void> setVolume(double v) async {
    final clamped = v.clamp(0.0, 1.0);
    state = state.copyWith(volume: clamped);
    try {
      await _player?.setVolume(clamped);
    } catch (_) {}
  }

  @override
  void dispose() {
    try {
      _player?.release();
      _player?.dispose();
    } catch (_) {}
    super.dispose();
  }
}

final musicSessionProvider =
    StateNotifierProvider<MusicSessionNotifier, MusicSessionState>((ref) {
  return MusicSessionNotifier();
});
