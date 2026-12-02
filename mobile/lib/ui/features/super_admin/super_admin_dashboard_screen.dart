import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../core/fitlife_providers.dart';

class SuperAdminDashboardScreen extends ConsumerStatefulWidget {
  const SuperAdminDashboardScreen({super.key});

  @override
  ConsumerState<SuperAdminDashboardScreen> createState() =>
      _SuperAdminDashboardScreenState();
}

class _SuperAdminDashboardScreenState
    extends ConsumerState<SuperAdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  Map<String, dynamic>? _overview;
  List<Map<String, dynamic>> _logins = [];
  List<Map<String, dynamic>> _activities = [];
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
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
        repo.getSuperAdminLogins(),
        repo.getSuperAdminActivities(),
        repo.getSuperAdminUsers(),
      ]);
      if (!mounted) return;
      setState(() {
        _overview = results[0] as Map<String, dynamic>;
        _logins = results[1] as List<Map<String, dynamic>>;
        _activities = results[2] as List<Map<String, dynamic>>;
        _users = results[3] as List<Map<String, dynamic>>;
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

  @override
  Widget build(BuildContext context) {
    final metrics = _overview?['metrics'] as Map<String, dynamic>?;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Super Admin Console'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadAll,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Logins'),
            Tab(text: 'All Activity'),
            Tab(text: 'Users'),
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
              : Column(
                  children: [
                    if (metrics != null)
                      Padding(
                        padding: const EdgeInsets.all(FitTokens.s12),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _KpiChip('Users', '${metrics['total_users']}'),
                              _KpiChip('Logins Today', '${metrics['logins_today']}'),
                              _KpiChip('Failed Logins', '${metrics['failed_logins_today']}'),
                              _KpiChip('Workouts', '${metrics['total_workout_sessions']}'),
                              _KpiChip('Meals', '${metrics['total_meal_logs']}'),
                              _KpiChip('AI Chats', '${metrics['total_ai_messages']}'),
                            ],
                          ),
                        ),
                      ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabs,
                        children: [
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
                                      ? FitTokens.coralAlert.withValues(alpha: 0.45)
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
                          ListView.builder(
                            padding: const EdgeInsets.all(FitTokens.s12),
                            itemCount: _users.length,
                            itemBuilder: (_, i) {
                              final u = _users[i];
                              final active = u['is_active'] == true;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: GlassCard(
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text('${u['full_name']} (${u['role']})'),
                                    subtitle: Text(
                                      '${u['email']}\nLast login: ${u['last_login_at'] ?? 'Never'}',
                                    ),
                                    trailing: Switch(
                                      value: active,
                                      onChanged: u['role'] == 'super_admin'
                                          ? null
                                          : (val) async {
                                              await ref
                                                  .read(fitLifeRepositoryProvider)
                                                  .setSuperAdminUserActive(
                                                      u['id'] as int, val);
                                              _loadAll();
                                            },
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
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
