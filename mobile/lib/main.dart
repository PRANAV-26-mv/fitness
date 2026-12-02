import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'core/network/api_client.dart';
import 'core/services/notification_service.dart';
import 'core/theme/fitlife_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/glass_card.dart';
import 'l10n/app_localizations.dart';
import 'ui/core/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  await ApiConfig.loadSavedBaseUrl();
  await LocalNotificationService().initialize();
  runApp(const ProviderScope(child: FitLifeApp()));
}

class FitLifeApp extends ConsumerWidget {
  const FitLifeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'FitLife AI',
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        physics: const BouncingScrollPhysics(),
      ),
      themeMode: themeMode,
      theme: FitLifeTheme.light(),
      darkTheme: FitLifeTheme.dark(),
      builder: (context, child) =>
          GlassBackdrop(child: child ?? const SizedBox.shrink()),
      locale: locale,
      supportedLocales: const [
        Locale('en'),
        Locale('ta'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
