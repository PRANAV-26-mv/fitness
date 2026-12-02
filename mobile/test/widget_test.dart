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
import 'package:fitlife_ai/core/storage/secure_storage.dart';
import 'package:fitlife_ai/domain/models/user_models.dart';
import 'package:fitlife_ai/ui/features/auth/auth_provider.dart';
import 'package:fitlife_ai/ui/features/auth/login_register_screen.dart';
import 'package:fitlife_ai/ui/features/auth/service_stopped_screen.dart';
import 'package:fitlife_ai/ui/features/auth/welcome_screen.dart';
import 'package:fitlife_ai/ui/features/workout/music_session_sheet.dart';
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
}
