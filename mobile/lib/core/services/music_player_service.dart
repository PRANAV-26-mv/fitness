import 'dart:async';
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
        ) {
    if (_enableNativeAudio) {
      _initPlayer();
    }
  }

  final bool _enableNativeAudio;
  AudioPlayer? _player;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;

  void _initPlayer() {
    try {
      _player = AudioPlayer();
      _player!.setReleaseMode(ReleaseMode.loop);
      _player!.setVolume(state.volume);
      _posSub = _player!.onPositionChanged.listen((pos) {
        if (mounted) state = state.copyWith(position: pos);
      });
      _durSub = _player!.onDurationChanged.listen((dur) {
        if (mounted) state = state.copyWith(duration: dur);
      });
    } catch (_) {
      _player = null;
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
    if (_player == null) return;
    try {
      await _player!.stop();
      if (track.isCustomStream) {
        await _player!.play(UrlSource(track.streamUrl!));
      } else if (track.assetPath != null) {
        await _player!.play(AssetSource(track.assetPath!));
      }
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
      if (state.position > Duration.zero && _player != null) {
        state = state.copyWith(isPlaying: true, clearError: true);
        try {
          await _player!.resume();
          return;
        } catch (_) {}
      }
      await playTrack(state.currentTrack);
    }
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
    _posSub?.cancel();
    _durSub?.cancel();
    try {
      _player?.dispose();
    } catch (_) {}
    super.dispose();
  }
}

final musicSessionProvider =
    StateNotifierProvider<MusicSessionNotifier, MusicSessionState>((ref) {
  return MusicSessionNotifier();
});
