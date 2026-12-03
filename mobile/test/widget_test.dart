import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitlife_ai/core/theme/fitlife_theme.dart';
import 'package:fitlife_ai/core/theme/fitlife_tokens.dart';
import 'package:fitlife_ai/core/widgets/glass_card.dart';
import 'package:fitlife_ai/core/widgets/progress_ring.dart';
import 'package:fitlife_ai/core/widgets/server_url_dialog.dart';
import 'package:fitlife_ai/core/widgets/state_views.dart';
import 'package:fitlife_ai/l10n/app_localizations.dart';
import 'package:fitlife_ai/main.dart';
import 'package:fitlife_ai/core/network/api_client.dart';
import 'package:fitlife_ai/core/services/music_player_service.dart';
import 'package:fitlife_ai/core/services/push_inbox_provider.dart';
import 'package:fitlife_ai/core/services/trainer_voice_service.dart';
import 'package:fitlife_ai/core/storage/secure_storage.dart';
import 'package:fitlife_ai/domain/models/user_models.dart';
import 'package:fitlife_ai/ui/core/notification_bell_sheet.dart';
import 'package:fitlife_ai/ui/features/auth/auth_provider.dart';
import 'package:fitlife_ai/ui/features/auth/login_register_screen.dart';
import 'package:fitlife_ai/ui/features/auth/service_stopped_screen.dart';
import 'package:fitlife_ai/ui/features/auth/welcome_screen.dart';
import 'package:fitlife_ai/ui/features/workout/equipment_scanner_screen.dart';
import 'package:fitlife_ai/ui/features/workout/music_session_sheet.dart';
import 'package:fitlife_ai/ui/features/workout/personal_trainer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryTokenStorage extends SecureTokenStorage {
  String? _access;
  String? _refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  testWidgets('WelcomeScreen renders brand pillars and primary actions',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: FitLifeTheme.dark(),
          home: const WelcomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('FITLIFE AI'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
    expect(find.text('AI Daily Life Intelligence Engine'), findsOneWidget);
  });

  testWidgets('AnimatedProgressRing and DataProvenancePill render cleanly',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: FitLifeTheme.light(),
        home: const Scaffold(
          body: Column(
            children: [
              AnimatedProgressRing(
                progress: 0.75,
                size: 80,
                center: Text('75'),
              ),
              DataProvenancePill(source: 'device_measured'),
              DataProvenancePill(source: 'manual'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('75'), findsOneWidget);
    expect(find.text('Device'), findsOneWidget);
    expect(find.text('Manual'), findsOneWidget);
  });

  testWidgets('Tamil and English localizations load cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ta'),
        supportedLocales: const [Locale('en'), Locale('ta')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) =>
              Text(AppLocalizations.of(context)!.navHome),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('முகப்பு'), findsOneWidget);
  });

  testWidgets('FitLifeApp boots splash and routes to WelcomeScreen',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(_InMemoryTokenStorage()),
        ],
        child: const FitLifeApp(),
      ),
    );
    await tester.pump();
    expect(find.text('FITLIFE AI'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('LoginRegisterScreen toggles between Login and Register',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: FitLifeTheme.dark(),
          home: const LoginRegisterScreen(initialRegister: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.text('New to FitLife AI? Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('Create your FitLife AI account'), findsOneWidget);
    expect(find.text('Full Name'), findsOneWidget);
  });

  testWidgets(
      'LoginRegisterScreen hides Server URL from regular users & Server URL dialog updates ApiConfig.baseUrl',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: FitLifeTheme.dark(),
          home: const LoginRegisterScreen(initialRegister: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.dns_outlined), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        theme: FitLifeTheme.dark(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showServerUrlDialog(context),
              child: const Text('Open Server URL'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Server URL'));
    await tester.pumpAndSettle();
    expect(find.text('Backend Server URL'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).last,
      'https://fitlife-api.example.com/',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(ApiConfig.baseUrl, 'https://fitlife-api.example.com');
    await ApiConfig.resetBaseUrl();
  });

  test('UserModel.isSuperAdmin returns true only for pranavmv2007@gmail.com', () {
    final normal = UserModel.fromJson({
      'id': 1,
      'email': 'u@example.com',
      'full_name': 'User',
      'role': 'user',
    });
    final otherAdmin = UserModel.fromJson({
      'id': 2,
      'email': 'other@example.com',
      'full_name': 'Other',
      'role': 'super_admin',
    });
    final primaryAdmin = UserModel.fromJson({
      'id': 3,
      'email': 'pranavmv2007@gmail.com',
      'full_name': 'Pranav',
      'role': 'super_admin',
    });
    expect(normal.isSuperAdmin, isFalse);
    expect(otherAdmin.isSuperAdmin, isFalse);
    expect(primaryAdmin.isSuperAdmin, isTrue);
  });

  testWidgets('ServiceStoppedScreen displays maintenance notice when locked',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serviceBlockedMessageProvider
              .overrideWith((_) => 'Updating APK to v2.0. Please wait.'),
        ],
        child: MaterialApp(
          theme: FitLifeTheme.dark(),
          home: const ServiceStoppedScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('App Service Paused'), findsOneWidget);
    expect(find.text('Updating APK to v2.0. Please wait.'), findsOneWidget);
    expect(find.text('Check Service Status'), findsOneWidget);
    expect(find.byIcon(Icons.dns_outlined), findsNothing);
  });

  testWidgets('MusicSession auto-maps tracks across workout phases',
      (tester) async {
    final notifier = MusicSessionNotifier(enableNativeAudio: false);
    await notifier.autoMapToPhase(phase: 'warmup', intensity: 'moderate');
    expect(notifier.state.currentTrack.id, 'warmup_flow');

    await notifier.autoMapToPhase(phase: 'main', intensity: 'high');
    expect(notifier.state.currentTrack.id, 'cardio_sprint');

    await notifier.autoMapToPhase(phase: 'cooldown', intensity: 'moderate');
    expect(notifier.state.currentTrack.id, 'cooldown_drift');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          musicSessionProvider.overrideWith((_) => notifier),
        ],
        child: MaterialApp(
          theme: FitLifeTheme.dark(),
          home: const Scaffold(body: MusicSessionCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Twilight Recovery Drift'), findsOneWidget);
    expect(find.text('72 BPM'), findsOneWidget);
  });

  testWidgets('GlassBackdrop, GlassCard, and GlassPill render cleanly',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: FitLifeTheme.dark(),
        home: GlassBackdrop(
          child: Scaffold(
            body: Column(
              children: [
                const GlassCard(
                  tintColor: FitTokens.softViolet,
                  child: Text('Frosted Card'),
                ),
                GlassPill(
                  label: 'Glass Pill',
                  icon: Icons.blur_on_rounded,
                  onTap: () => tapped = true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Frosted Card'), findsOneWidget);
    await tester.tap(find.text('Glass Pill'));
    expect(tapped, isTrue);
  });

  test('UserModel.hasFeature respects Super Admin checkboxes by user ID', () {
    final controlledUser = UserModel.fromJson({
      'id': 7,
      'email': 'member@example.com',
      'full_name': 'Member',
      'role': 'user',
      'feature_flags': {
        'equipment_scanner': false,
        'personal_trainer': true,
      },
    });
    expect(controlledUser.hasFeature('equipment_scanner'), isFalse);
    expect(controlledUser.hasFeature('personal_trainer'), isTrue);

    final admin = UserModel.fromJson({
      'id': 1,
      'email': 'pranavmv2007@gmail.com',
      'full_name': 'Pranav',
      'role': 'super_admin',
      'feature_flags': {'equipment_scanner': false},
    });
    expect(admin.hasFeature('equipment_scanner'), isTrue);
  });

  testWidgets('PersonalTrainerScreen speaks good words cleanly',
      (tester) async {
    final trainerNotifier = TrainerVoiceNotifier(enableNativeTts: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trainerVoiceProvider.overrideWith((_) => trainerNotifier),
        ],
        child: MaterialApp(
          theme: FitLifeTheme.dark(),
          home: const PersonalTrainerScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Personal Trainer'), findsOneWidget);
    expect(find.text('Good Word'), findsOneWidget);

    await tester.tap(find.text('Push Set'));
    await tester.pumpAndSettle();
    expect(trainerNotifier.state.phase, 'active');
  });

  testWidgets('EquipmentScannerScreen renders camera scan and quick equipment chips',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: FitLifeTheme.dark(),
          home: const EquipmentScannerScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Equipment Scanner'), findsOneWidget);
    expect(find.text('Camera Scan'), findsOneWidget);
    expect(find.text('Dumbbell'), findsOneWidget);
  });

  testWidgets('Desktop website layout renders split hero on wide viewports',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: FitLifeTheme.dark(),
          home: const WelcomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('AI Fitness Web Portal'), findsOneWidget);
    expect(find.text('Start Free Account'), findsOneWidget);
    expect(find.text('AI Daily Life Intelligence Engine'), findsOneWidget);
  });

  testWidgets('NotificationBellButton renders unread count badge cleanly',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pushInboxProvider.overrideWith(
            (ref) => PushInboxNotifier(ref, deliverNative: false)
              ..state = const PushInboxState(
                items: [
                  {
                    'id': 1,
                    'channel': 'push',
                    'title': 'Broadcast',
                    'body': 'Welcome!',
                    'status': 'unread',
                  },
                ],
              ),
          ),
        ],
        child: MaterialApp(
          theme: FitLifeTheme.dark(),
          home: Scaffold(
            appBar: AppBar(actions: const [NotificationBellButton()]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_active_rounded), findsOneWidget);
  });
}
