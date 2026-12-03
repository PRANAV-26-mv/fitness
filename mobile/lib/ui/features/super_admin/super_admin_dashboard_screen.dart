import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/push_inbox_provider.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/server_url_dialog.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/web_layout.dart';
import '../../core/fitlife_providers.dart';
import '../../core/notification_bell_sheet.dart';

class SuperAdminDashboardScreen extends ConsumerStatefulWidget {
  const SuperAdminDashboardScreen({super.key});

  @override
  ConsumerState<SuperAdminDashboardScreen> createState() =>
      _SuperAdminDashboardScreenState();
}

class _SuperAdminDashboardScreenState
    extends ConsumerState<SuperAdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  final _msgCtrl = TextEditingController();
  final _userSearchCtrl = TextEditingController();
  String _userFilter = '';
  Map<String, dynamic>? _overview;
  List<Map<String, dynamic>> _activeUsers = [];
  List<Map<String, dynamic>> _logins = [];
  List<Map<String, dynamic>> _activities = [];
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  bool _togglingService = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _msgCtrl.dispose();
    _userSearchCtrl.dispose();
    super.dispose();
  }

  static const _featureLabels = <String, String>{
    'equipment_scanner': 'Equipment Scanner',
    'personal_trainer': 'Personal Trainer Voice',
    'music_session': 'Workout Music Session',
    'ai_coach': 'AI Coach',
    'nutrition_scanner': 'Nutrition & Food Scan',
    'health_tracking': 'Health & Sleep Tracking',
  };

  Future<void> _openUserFeaturesSheet(Map<String, dynamic> userRow) async {
    final userId = userRow['id'] as int;
    final rawFlags = userRow['feature_flags'] as Map? ?? const {};
    final localFlags = <String, bool>{
      for (final k in _featureLabels.keys) k: rawFlags[k] != false,
    };
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(FitTokens.s16),
          child: GlassCard(
            useBlur: true,
            blurSigma: 14,
            borderRadius: FitTokens.r24,
            accentBorder: FitTokens.electricLime.withValues(alpha: 0.45),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ID #$userId • ${userRow['full_name']}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  '${userRow['email']}',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const Divider(height: 20),
                ..._featureLabels.entries.map(
                  (entry) => CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.value),
                    value: localFlags[entry.key] ?? true,
                    onChanged: userRow['role'] == 'super_admin'
                        ? null
                        : (checked) async {
                            final nextVal = checked == true;
                            setModalState(() => localFlags[entry.key] = nextVal);
                            final saved = await ref
                                .read(fitLifeRepositoryProvider)
                                .setSuperAdminUserFeatures(userId, localFlags);
                            if (mounted) {
                              setState(() {
                                userRow['feature_flags'] = saved;
                              });
                            }
                          },
                  ),
                ),
                const SizedBox(height: FitTokens.s8),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(fitLifeRepositoryProvider);
      final results = await Future.wait([
        repo.getSuperAdminOverview(),
        repo.getSuperAdminActiveUsers(),
        repo.getSuperAdminLogins(),
        repo.getSuperAdminActivities(),
        repo.getSuperAdminUsers(),
      ]);
      if (!mounted) return;
      final ov = results[0] as Map<String, dynamic>;
      _msgCtrl.text = ov['maintenance_message'] as String? ?? '';
      setState(() {
        _overview = ov;
        _activeUsers = results[1] as List<Map<String, dynamic>>;
        _logins = results[2] as List<Map<String, dynamic>>;
        _activities = results[3] as List<Map<String, dynamic>>;
        _users = results[4] as List<Map<String, dynamic>>;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Super Admin access error: $e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggleService() async {
    final currentlyEnabled = _overview?['service_enabled'] != false;
    setState(() => _togglingService = true);
    try {
      await ref.read(fitLifeRepositoryProvider).setSuperAdminServiceStatus(
            !currentlyEnabled,
            message: _msgCtrl.text,
          );
      await _loadAll();
    } finally {
      if (mounted) setState(() => _togglingService = false);
    }
  }

  Future<void> _openPushBroadcastDialog() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    var includeAdmin = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Broadcast Push Notification'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: FitTokens.s8),
              TextField(
                controller: bodyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Message'),
              ),
              const SizedBox(height: FitTokens.s8),
              TextField(
                controller: targetCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Target User ID (Blank = All Users)',
                ),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Also send to Super Admin'),
                value: includeAdmin,
                onChanged: (v) => setD(() => includeAdmin = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                final body = bodyCtrl.text.trim();
                if (title.length < 2 || body.length < 2) return;
                final targetId = int.tryParse(targetCtrl.text.trim());
                final res = await ref
                    .read(fitLifeRepositoryProvider)
                    .broadcastPushNotification(
                      title: title,
                      body: body,
                      targetUserId: targetId,
                      includeSuperAdmin: includeAdmin,
                    );
                await ref.read(pushInboxProvider.notifier).refresh();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          'Push notification sent to ${res['sent_count']} users!'),
                    ),
                  );
                }
              },
              child: const Text('Send Push'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    bodyCtrl.dispose();
    targetCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _overview?['metrics'] as Map<String, dynamic>?;
    final serviceEnabled = _overview?['service_enabled'] != false;

    return GlassBackdrop.ensure(
      context: context,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Super Admin Console'),
          actions: [
            const NotificationBellButton(),
            IconButton(
              tooltip: 'Send Push Notification',
              icon: const Icon(Icons.campaign_rounded),
              onPressed: _openPushBroadcastDialog,
            ),
            IconButton(
              tooltip: 'Server URL (${ApiConfig.baseUrl})',
              icon: const Icon(Icons.dns_outlined),
              onPressed: () async {
                await showServerUrlDialog(context);
                if (mounted) setState(() {});
              },
            ),
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadAll,
            ),
          ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Active Now'),
            Tab(text: 'Logins'),
            Tab(text: 'All Activity'),
            Tab(text: 'Accounts'),
          ],
        ),
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(FitTokens.s16),
              child: FitSkeletonBox(height: 200),
            )
          : _error != null
              ? Center(
                  child: FitErrorState(message: _error!, onRetry: _loadAll),
                )
              : Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: useWebsiteLayout(context) ? 1180 : double.infinity,
                    ),
                    child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          FitTokens.s12, FitTokens.s12, FitTokens.s12, 0),
                      child: GlassCard(
                        accentBorder: (serviceEnabled
                                ? FitTokens.emeraldSuccess
                                : FitTokens.coralAlert)
                            .withValues(alpha: 0.6),
                        padding: const EdgeInsets.all(FitTokens.s12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  serviceEnabled
                                      ? Icons.power_settings_new_rounded
                                      : Icons.pause_circle_filled_rounded,
                                  color: serviceEnabled
                                      ? FitTokens.emeraldSuccess
                                      : FitTokens.coralAlert,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    serviceEnabled
                                        ? 'APK Service: RUNNING'
                                        : 'APK Service: STOPPED (All Users Locked)',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _msgCtrl,
                              decoration: const InputDecoration(
                                labelText: 'APK Maintenance Notice',
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: serviceEnabled
                                    ? FitTokens.coralAlert
                                    : FitTokens.emeraldSuccess,
                                foregroundColor: FitTokens.darkBg,
                              ),
                              onPressed:
                                  _togglingService ? null : _toggleService,
                              child: Text(serviceEnabled
                                  ? 'Stop Entire APK Service (For Update)'
                                  : 'Resume Entire APK Service'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (metrics != null)
                      Padding(
                        padding: const EdgeInsets.all(FitTokens.s12),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _KpiChip('Logged In',
                                  '${metrics['logged_in_sessions']}'),
                              _KpiChip('Using Now',
                                  '${metrics['using_service_now']}'),
                              _KpiChip('Users', '${metrics['total_users']}'),
                              _KpiChip(
                                  'Logins Today', '${metrics['logins_today']}'),
                              _KpiChip('Failed Logins',
                                  '${metrics['failed_logins_today']}'),
                              _KpiChip('Workouts',
                                  '${metrics['total_workout_sessions']}'),
                            ],
                          ),
                        ),
                      ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabs,
                        children: [
                          _activeUsers.isEmpty
                              ? const Center(
                                  child: FitEmptyState(
                                    icon: Icons.people_outline_rounded,
                                    title: 'No Active Sessions',
                                    subtitle:
                                        'Users appear here as soon as they log in.',
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.all(FitTokens.s12),
                                  itemCount: _activeUsers.length,
                                  itemBuilder: (_, i) {
                                    final u = _activeUsers[i];
                                    final usingNow =
                                        u['using_service_now'] == true;
                                    final loggedIn = u['is_logged_in'] == true;
                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 8),
                                      child: GlassCard(
                                        child: ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(
                                            usingNow
                                                ? Icons.circle
                                                : Icons.circle_outlined,
                                            size: 14,
                                            color: usingNow
                                                ? FitTokens.electricLime
                                                : FitTokens.emeraldSuccess,
                                          ),
                                          title: Text(
                                              '${u['full_name']} (${u['email']})'),
                                          subtitle: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const SizedBox(height: 4),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: [
                                                  GlassPill(
                                                    label: loggedIn
                                                        ? 'Logged In'
                                                        : 'Offline',
                                                    accentColor: loggedIn
                                                        ? FitTokens
                                                            .emeraldSuccess
                                                        : FitTokens
                                                            .textSecondaryDark,
                                                  ),
                                                  GlassPill(
                                                    label: usingNow
                                                        ? 'Active Now'
                                                        : 'Idle',
                                                    accentColor: usingNow
                                                        ? FitTokens.electricLime
                                                        : FitTokens.softViolet,
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Feature: ${u['last_active_endpoint']}\nIP: ${u['ip_address']} • Active: ${u['last_active_at'] ?? '-'}',
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                          ListView.builder(
                            padding: const EdgeInsets.all(FitTokens.s12),
                            itemCount: _logins.length,
                            itemBuilder: (_, i) {
                              final row = _logins[i];
                              final failed = row['event_type'] == 'login_failed';
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: GlassCard(
                                  accentBorder: failed
                                      ? FitTokens.coralAlert
                                          .withValues(alpha: 0.45)
                                      : null,
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      failed
                                          ? Icons.gpp_bad_outlined
                                          : Icons.verified_user_outlined,
                                      color: failed
                                          ? FitTokens.coralAlert
                                          : FitTokens.emeraldSuccess,
                                    ),
                                    title: Text(
                                        '${row['event_type']} • ${row['email'] ?? '-'}'),
                                    subtitle: Text(
                                      'IP: ${row['ip_address'] ?? '-'} • ${row['created_at']}',
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          ListView.builder(
                            padding: const EdgeInsets.all(FitTokens.s12),
                            itemCount: _activities.length,
                            itemBuilder: (_, i) {
                              final row = _activities[i];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: GlassCard(
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                        '${row['user_name']} (${row['category']})'),
                                    subtitle: Text(
                                      '${row['summary']}\n${row['timestamp']}',
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                    FitTokens.s12, FitTokens.s12, FitTokens.s12, 0),
                                child: TextField(
                                  controller: _userSearchCtrl,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    labelText: 'Find User by ID or Email',
                                    prefixIcon: Icon(Icons.search_rounded),
                                  ),
                                  onChanged: (v) => setState(
                                      () => _userFilter = v.trim().toLowerCase()),
                                ),
                              ),
                              Expanded(
                                child: Builder(
                                  builder: (_) {
                                    final filtered = _users.where((u) {
                                      if (_userFilter.isEmpty) return true;
                                      return '${u['id']}'.contains(_userFilter) ||
                                          '${u['email']}'
                                              .toLowerCase()
                                              .contains(_userFilter) ||
                                          '${u['full_name']}'
                                              .toLowerCase()
                                              .contains(_userFilter);
                                    }).toList();
                                    return ListView.builder(
                                      padding: const EdgeInsets.all(FitTokens.s12),
                                      itemCount: filtered.length,
                                      itemBuilder: (_, i) {
                                        final u = filtered[i];
                                        final active = u['is_active'] == true;
                                        final usingNow =
                                            u['using_service_now'] == true;
                                        final loggedIn =
                                            u['is_logged_in'] == true;
                                        final loginStatus = u['login_status']
                                                as String? ??
                                            (usingNow
                                                ? 'Active Now'
                                                : (loggedIn
                                                    ? 'Logged In'
                                                    : 'Signed Out'));
                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 8),
                                          child: GlassCard(
                                            child: ListTile(
                                              contentPadding: EdgeInsets.zero,
                                              title: Text(
                                                  'ID #${u['id']} • ${u['full_name']}'),
                                              subtitle: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const SizedBox(height: 4),
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 4,
                                                    children: [
                                                      GlassPill(
                                                        label: loginStatus,
                                                        accentColor: usingNow
                                                            ? FitTokens
                                                                .electricLime
                                                            : (loggedIn
                                                                ? FitTokens
                                                                    .emeraldSuccess
                                                                : FitTokens
                                                                    .textSecondaryDark),
                                                      ),
                                                      GlassPill(
                                                        label: active
                                                            ? 'Account Active'
                                                            : 'Suspended',
                                                        accentColor: active
                                                            ? FitTokens
                                                                .hydrationCyan
                                                            : FitTokens
                                                                .coralAlert,
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    '${u['email']} (${u['role']})\nLast login: ${u['last_login_at'] ?? 'Never'}',
                                                  ),
                                                ],
                                              ),
                                              trailing: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  IconButton(
                                                    tooltip: 'Session Controls',
                                                    icon: const Icon(
                                                      Icons.checklist_rounded,
                                                      color: FitTokens
                                                          .hydrationCyan,
                                                    ),
                                                    onPressed: () =>
                                                        _openUserFeaturesSheet(u),
                                                  ),
                                                  Switch(
                                                    value: active,
                                                    onChanged: u['role'] ==
                                                            'super_admin'
                                                        ? null
                                                        : (val) async {
                                                            await ref
                                                                .read(
                                                                    fitLifeRepositoryProvider)
                                                                .setSuperAdminUserActive(
                                                                    u['id'] as int,
                                                                    val);
                                                            _loadAll();
                                                          },
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                  ),
                ),
      ),
    );
  }
}

class _KpiChip extends StatelessWidget {
  const _KpiChip(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          children: [
            Text(value, style: Theme.of(context).textTheme.titleLarge),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
