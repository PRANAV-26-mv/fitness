import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/push_inbox_provider.dart';
import '../../core/theme/fitlife_tokens.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/web_layout.dart';
import '../../l10n/app_localizations.dart';
import '../features/auth/auth_provider.dart';
import 'notification_bell_sheet.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  PushInboxNotifier? _pushNotifier;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pushNotifier = ref.read(pushInboxProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _pushNotifier?.startForegroundSync();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _pushNotifier?.pauseForegroundSync();
    } else if (state == AppLifecycleState.resumed) {
      _pushNotifier?.startForegroundSync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pushNotifier?.pauseForegroundSync();
    super.dispose();
  }

  void _onTap(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWeb = useWebsiteLayout(context);
    final user = ref.watch(authProvider).user;

    ref.listen<PushInboxState>(pushInboxProvider, (prev, next) {
      final alert = next.latestAlert;
      if (alert != null && alert['id'] != prev?.latestAlert?['id']) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${alert['title']}: ${alert['body']}'),
          ),
        );
        ref.read(pushInboxProvider.notifier).dismissAlertBanner();
      }
    });

    final body = TweenAnimationBuilder<double>(
      key: ValueKey<int>(widget.navigationShell.currentIndex),
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 8),
          child: child,
        ),
      ),
      child: widget.navigationShell,
    );

    if (isWeb) {
      final navItems = [
        (Icons.space_dashboard_rounded, l10n.navHome),
        (Icons.fitness_center_rounded, l10n.navWorkout),
        (Icons.restaurant_rounded, l10n.navNutrition),
        (Icons.favorite_rounded, l10n.navHealth),
        (Icons.auto_awesome_rounded, l10n.navCoach),
        (Icons.person_rounded, l10n.navProfile),
      ];
      return Scaffold(
        body: Column(
          children: [
            // Website Top Header Bar
            Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: FitTokens.s24),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xCC111624)
                    : Colors.white.withValues(alpha: 0.78),
                border: Border(
                  bottom: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          FitTokens.electricLime,
                          FitTokens.hydrationCyan,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(FitTokens.r12),
                    ),
                    child: const Icon(Icons.bolt_rounded,
                        size: 20, color: FitTokens.darkBg),
                  ),
                  const SizedBox(width: FitTokens.s12),
                  Text('FITLIFE AI',
                      style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  if (user?.hasFeature('equipment_scanner') ?? true)
                    Padding(
                      padding: const EdgeInsets.only(right: FitTokens.s8),
                      child: GlassPill(
                        icon: Icons.qr_code_scanner_rounded,
                        label: 'Scan Equipment',
                        accentColor: FitTokens.hydrationCyan,
                        onTap: () => context.push('/equipment-scan'),
                      ),
                    ),
                  if (user?.hasFeature('personal_trainer') ?? true)
                    Padding(
                      padding: const EdgeInsets.only(right: FitTokens.s8),
                      child: GlassPill(
                        icon: Icons.record_voice_over_rounded,
                        label: 'Trainer Voice',
                        accentColor: FitTokens.softViolet,
                        onTap: () => context.push('/trainer'),
                      ),
                    ),
                  if (user?.isSuperAdmin == true)
                    GlassPill(
                      icon: Icons.admin_panel_settings_rounded,
                      label: 'Super Admin',
                      accentColor: FitTokens.electricLime,
                      onTap: () => context.push('/super-admin'),
                    ),
                  const SizedBox(width: FitTokens.s8),
                  const NotificationBellButton(),
                ],
              ),
            ),
            // Website Left Sidebar + Centered Main Canvas
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 236,
                    padding: const EdgeInsets.all(FitTokens.s16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xAA0E1320)
                          : Colors.white.withValues(alpha: 0.56),
                      border: Border(
                        right: BorderSide(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < navItems.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: _WebsiteNavTile(
                              icon: navItems[i].$1,
                              label: navItems[i].$2,
                              selected: widget.navigationShell.currentIndex == i,
                              onTap: () => _onTap(i),
                            ),
                          ),
                        const Spacer(),
                        if (user != null)
                          GlassCard(
                            padding: const EdgeInsets.all(FitTokens.s12),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: FitTokens.electricLime,
                                  child: Text(
                                    user.fullName.substring(0, 1).toUpperCase(),
                                    style: const TextStyle(
                                      color: FitTokens.darkBg,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user.fullName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13),
                                      ),
                                      Text(
                                        user.isSuperAdmin
                                            ? 'Super Admin'
                                            : 'Member',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: body,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(
          FitTokens.s12,
          0,
          FitTokens.s12,
          FitTokens.s12,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(FitTokens.r24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          Colors.white.withValues(alpha: 0.13),
                          Colors.white.withValues(alpha: 0.05),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.86),
                          Colors.white.withValues(alpha: 0.64),
                        ],
                ),
                borderRadius: BorderRadius.circular(FitTokens.r24),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.18)
                      : Colors.white.withValues(alpha: 0.92),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.10),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: NavigationBar(
                height: 68,
                backgroundColor: Colors.transparent,
                elevation: 0,
                selectedIndex: widget.navigationShell.currentIndex,
                onDestinationSelected: _onTap,
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.space_dashboard_outlined),
                    selectedIcon: const Icon(Icons.space_dashboard_rounded),
                    label: l10n.navHome,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.fitness_center_outlined),
                    selectedIcon: const Icon(Icons.fitness_center_rounded),
                    label: l10n.navWorkout,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.restaurant_outlined),
                    selectedIcon: const Icon(Icons.restaurant_rounded),
                    label: l10n.navNutrition,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.favorite_outline_rounded),
                    selectedIcon: const Icon(Icons.favorite_rounded),
                    label: l10n.navHealth,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.auto_awesome_outlined),
                    selectedIcon: const Icon(Icons.auto_awesome_rounded),
                    label: l10n.navCoach,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.person_outline_rounded),
                    selectedIcon: const Icon(Icons.person_rounded),
                    label: l10n.navProfile,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WebsiteNavTile extends StatelessWidget {
  const _WebsiteNavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor =
        isDark ? FitTokens.electricLime : FitTokens.electricLimeAccessible;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(FitTokens.r16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? activeColor.withValues(alpha: isDark ? 0.16 : 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(FitTokens.r16),
            border: Border.all(
              color: selected
                  ? activeColor.withValues(alpha: 0.45)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? activeColor
                    : (isDark
                        ? FitTokens.textSecondaryDark
                        : FitTokens.textSecondaryLight),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? activeColor
                      : (isDark
                          ? FitTokens.textPrimaryDark
                          : FitTokens.textPrimaryLight),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
