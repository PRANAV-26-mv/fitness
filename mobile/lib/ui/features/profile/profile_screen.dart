import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/server_url_dialog.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/fitlife_providers.dart';
import '../auth/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  List<Map<String, dynamic>> _reminders = [];
  bool _calendarConsent = false;

  @override
  void initState() {
    super.initState();
    _loadExtras();
  }

  Future<void> _loadExtras() async {
    final repo = ref.read(fitLifeRepositoryProvider);
    final rems = await repo.getReminders();
    final cal = await repo.getCalendarConnections();
    final conns = List<Map<String, dynamic>>.from(
        cal['connections'] as List? ?? const []);
    if (mounted) {
      setState(() {
        _reminders = rems;
        _calendarConsent =
            conns.any((c) => c['permission_granted'] == true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = ref.watch(authProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final gamAsync = ref.watch(gamificationProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navProfile)),
      body: ListView(
        padding: const EdgeInsets.all(FitTokens.s16),
        children: [
          GlassCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: FitTokens.electricLime,
                  child: Text(
                    (auth.user?.fullName ?? 'F').substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                        color: FitTokens.darkBg,
                        fontWeight: FontWeight.w800,
                        fontSize: 22),
                  ),
                ),
                const SizedBox(width: FitTokens.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(auth.user?.fullName ?? 'FitLife Member',
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(auth.user?.email ?? '',
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Re-run Onboarding',
                  icon: const Icon(Icons.tune_rounded),
                  onPressed: () => context.go('/onboarding'),
                ),
              ],
            ),
          ),
          const SizedBox(height: FitTokens.s16),

          if (auth.user?.isSuperAdmin == true) ...[
            GlassCard(
              tintColor: FitTokens.electricLime,
              accentBorder: FitTokens.electricLime.withValues(alpha: 0.55),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.admin_panel_settings_rounded,
                        color: FitTokens.electricLime),
                    title: const Text('Super Admin Console'),
                    subtitle: const Text(
                        'Live users, logins, activity, service switch & accounts'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/super-admin'),
                  ),
                  const Divider(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.dns_outlined,
                        color: FitTokens.hydrationCyan),
                    title: const Text('Backend Server URL'),
                    subtitle: Text(ApiConfig.baseUrl),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () async {
                      await showServerUrlDialog(context);
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: FitTokens.s16),
          ],

          // Gamification Showcase
          gamAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (g) {
              final achievements = List<Map<String, dynamic>>.from(
                  g['achievements'] as List? ?? const []);
              return GlassCard(
                accentBorder: FitTokens.softViolet.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Level ${g['level_tier']} • ${g['points']} Fitness Points • ${g['current_streak']}d Streak',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: achievements.map((a) {
                        final earned = a['earned'] == true;
                        return Chip(
                          avatar: Icon(
                            earned ? Icons.verified_rounded : Icons.lock_outline,
                            size: 16,
                            color: earned
                                ? FitTokens.electricLime
                                : FitTokens.textSecondaryDark,
                          ),
                          label: Text(a['title'] as String),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: FitTokens.s16),

          // Preferences (Theme, Language, Calendar)
          GlassCard(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.themeLabel),
                  subtitle: Text(
                      themeMode == ThemeMode.dark ? 'Dark Charcoal' : 'Light Mode'),
                  value: themeMode == ThemeMode.dark,
                  onChanged: (_) =>
                      ref.read(themeModeProvider.notifier).toggle(),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.languageLabel),
                  trailing: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'en', label: Text('EN')),
                      ButtonSegment(value: 'ta', label: Text('தமிழ்')),
                    ],
                    selected: {locale.languageCode},
                    onSelectionChanged: (s) async {
                      final code = s.first;
                      await ref
                          .read(localeProvider.notifier)
                          .setLocale(Locale(code));
                      await ref
                          .read(authRepositoryProvider)
                          .updateUserSettings({'preferred_language': code});
                    },
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Personal Calendar Permission'),
                  subtitle: const Text(
                      'Allow Daily Intelligence Engine to check schedule conflicts'),
                  value: _calendarConsent,
                  onChanged: (val) async {
                    await ref
                        .read(fitLifeRepositoryProvider)
                        .setCalendarConsent('personal', val);
                    setState(() => _calendarConsent = val);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: FitTokens.s16),

          // Smart Reminders
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Smart Reminders',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                ..._reminders.map((r) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${r['title']} (${r['scheduled_time']})'),
                      subtitle: Text(r['message'] as String),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Snooze 15m',
                            icon: const Icon(Icons.snooze_rounded, size: 20),
                            onPressed: () async {
                              await ref
                                  .read(fitLifeRepositoryProvider)
                                  .snoozeReminder(r['id'] as int, 15);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Snoozed for 15 minutes')),
                                );
                              }
                            },
                          ),
                          Switch(
                            value: r['is_enabled'] as bool,
                            onChanged: (_) async {
                              await ref
                                  .read(fitLifeRepositoryProvider)
                                  .toggleReminder(r['id'] as int);
                              _loadExtras();
                            },
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: FitTokens.s16),

          // Privacy & Account Actions
          OutlinedButton.icon(
            onPressed: () async {
              final data =
                  await ref.read(authRepositoryProvider).exportData();
              if (context.mounted) {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Health & Profile Data Export'),
                    content: Text(
                      'Exported at: ${data['exported_at']}\nRecords: ${data['counts']}',
                    ),
                    actions: [
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close')),
                    ],
                  ),
                );
              }
            },
            icon: const Icon(Icons.download_rounded),
            label: const Text('Export My Health Data'),
          ),
          const SizedBox(height: FitTokens.s12),
          FilledButton.icon(
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) context.go('/welcome');
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Secure Logout'),
          ),
          const SizedBox(height: FitTokens.s12),
          if (auth.user?.isSuperAdmin == true)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: FitTokens.s8),
              child: Text(
                'Protected Super Admin Account (pranavmv2007@gmail.com) cannot be deleted.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: FitTokens.electricLime),
              ),
            )
          else
            TextButton(
              onPressed: () async {
                await ref.read(authProvider.notifier).deleteAccount();
                if (context.mounted) context.go('/welcome');
              },
              child: const Text('Delete Account Permanently',
                  style: TextStyle(color: FitTokens.coralAlert)),
            ),
        ],
      ),
    );
  }
}
