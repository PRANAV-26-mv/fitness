import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

const Map<String, Map<String, List<String>>> trainerGoodWordsCatalog = {
  'en': {
    'intro': [
      'You showed up today — that is already a win!',
      'Deep breath. Let us start smoothly at your own pace.',
    ],
    'warmup': [
      'Easy, smooth movements. Warm up your joints cleanly.',
      'Breathe relaxed and let your muscles wake up.',
    ],
    'active': [
      'You have got this! Clean form, strong focus!',
      'Great energy! Keep pushing with steady breathing.',
      'Every rep counts. Stay proud and stay controlled!',
    ],
    'rest': [
      'Awesome set! Take a quick sip of water and breathe.',
      'Good work — let your heart rate settle gently.',
    ],
    'cooldown': [
      'Slow stretches now. Thank your body for working hard.',
      'Heart rate calming down nicely. Great discipline!',
    ],
    'celebrate': [
      'Amazing finish! You crushed this session today!',
      'Be proud of yourself — steady habits build real strength.',
    ],
  },
  'ta': {
    'intro': [
      'Vanakkam! Indru neenga vandhadhe periya vetri!',
      'Porumaiya aarambikkalam. Oru nalla moochu vidunga.',
    ],
    'warmup': [
      'Medhuva warm up pannunga. Udal soodagattum.',
      'Nalla moochu edunga, joints free aagattum.',
    ],
    'active': [
      'Super effort! Clean form-oda seinga, neenga strong!',
      'Vidama pannunga! Indha set romba nalla pogudhu.',
      'Nalla focus! Ovvoru rep-um ungalai strong aakkum.',
    ],
    'rest': [
      'Arumaiyana set! Konjam thanni kudichittu rest edunga.',
      'Nalla work! Moochu relax pannikonga.',
    ],
    'cooldown': [
      'Medhuva stretch pannunga. Udal romba nalla work pannirukku.',
      'Nalla discipline! Heartbeat relaxed aagudhu.',
    ],
    'celebrate': [
      'Kalakkeeteenga! Innikku workout super-a mudinjadhu!',
      'Ungala ninachu perumai padunga. Nalla rest edunga!',
    ],
  },
};

class TrainerVoiceState {
  const TrainerVoiceState({
    this.phase = 'intro',
    this.language = 'en',
    this.quoteIndex = 0,
    this.currentPhrase = 'You showed up today — that is already a win!',
    this.isSpeaking = false,
    this.autoCoachActive = false,
  });

  final String phase;
  final String language;
  final int quoteIndex;
  final String currentPhrase;
  final bool isSpeaking;
  final bool autoCoachActive;

  TrainerVoiceState copyWith({
    String? phase,
    String? language,
    int? quoteIndex,
    String? currentPhrase,
    bool? isSpeaking,
    bool? autoCoachActive,
  }) {
    return TrainerVoiceState(
      phase: phase ?? this.phase,
      language: language ?? this.language,
      quoteIndex: quoteIndex ?? this.quoteIndex,
      currentPhrase: currentPhrase ?? this.currentPhrase,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      autoCoachActive: autoCoachActive ?? this.autoCoachActive,
    );
  }
}

class TrainerVoiceNotifier extends StateNotifier<TrainerVoiceState> {
  TrainerVoiceNotifier({bool enableNativeTts = true})
      : _enableNativeTts = enableNativeTts,
        super(const TrainerVoiceState());

  final bool _enableNativeTts;
  FlutterTts? _tts;
  Timer? _autoTimer;

  Future<FlutterTts?> _ensureTts() async {
    if (!_enableNativeTts) return null;
    if (_tts != null) return _tts;
    try {
      final tts = FlutterTts();
      await tts.setSpeechRate(0.47);
      await tts.setPitch(1.04);
      await tts.setVolume(0.95);
      tts.setCompletionHandler(() {
        if (mounted) state = state.copyWith(isSpeaking: false);
      });
      tts.setCancelHandler(() {
        if (mounted) state = state.copyWith(isSpeaking: false);
      });
      _tts = tts;
      return tts;
    } catch (_) {
      return null;
    }
  }

  String _phraseFor(String lang, String phase, int idx) {
    final map = trainerGoodWordsCatalog[lang] ?? trainerGoodWordsCatalog['en']!;
    final list = map[phase] ?? map['active']!;
    return list[idx % list.length];
  }

  Future<void> speakText(String text) async {
    state = state.copyWith(currentPhrase: text, isSpeaking: _enableNativeTts);
    final tts = await _ensureTts();
    if (tts == null) return;
    try {
      await tts.stop();
      await tts.setLanguage(state.language == 'ta' ? 'ta-IN' : 'en-IN');
      await tts.speak(text);
    } catch (_) {
      if (mounted) state = state.copyWith(isSpeaking: false);
    }
  }

  Future<void> setPhase(String phase, {bool speak = true}) async {
    final phrase = _phraseFor(state.language, phase, 0);
    state = state.copyWith(phase: phase, quoteIndex: 0, currentPhrase: phrase);
    if (speak) {
      await speakText(phrase);
    }
  }

  Future<void> setLanguage(String language, {bool speak = true}) async {
    final lang = language == 'ta' ? 'ta' : 'en';
    final phrase = _phraseFor(lang, state.phase, 0);
    state = state.copyWith(language: lang, quoteIndex: 0, currentPhrase: phrase);
    if (speak) {
      await speakText(phrase);
    }
  }

  Future<void> nextGoodWords({bool speak = true}) async {
    final nextIdx = state.quoteIndex + 1;
    final phrase = _phraseFor(state.language, state.phase, nextIdx);
    state = state.copyWith(quoteIndex: nextIdx, currentPhrase: phrase);
    if (speak) {
      await speakText(phrase);
    }
  }

  Future<void> toggleAutoCoach() async {
    final next = !state.autoCoachActive;
    _autoTimer?.cancel();
    state = state.copyWith(autoCoachActive: next);
    if (next) {
      await speakText(state.currentPhrase);
      _autoTimer = Timer.periodic(const Duration(seconds: 16), (_) {
        if (mounted && state.autoCoachActive) {
          nextGoodWords(speak: true);
        }
      });
    } else {
      await stopSpeaking();
    }
  }

  Future<void> stopSpeaking() async {
    _autoTimer?.cancel();
    if (mounted) {
      state = state.copyWith(isSpeaking: false, autoCoachActive: false);
    }
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    try {
      _tts?.stop();
    } catch (_) {}
    super.dispose();
  }
}

final trainerVoiceProvider =
    StateNotifierProvider<TrainerVoiceNotifier, TrainerVoiceState>((ref) {
  return TrainerVoiceNotifier();
});
