import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/fitlife_repository.dart';
import '../../ui/core/fitlife_providers.dart';
import '../../ui/features/auth/auth_provider.dart';
import 'notification_service.dart';

class PushInboxState {
  const PushInboxState({
    this.items = const [],
    this.latestAlert,
    this.loading = false,
  });

  final List<Map<String, dynamic>> items;
  final Map<String, dynamic>? latestAlert;
  final bool loading;

  int get unreadCount =>
      items.where((element) => element['status'] == 'unread').length;

  PushInboxState copyWith({
    List<Map<String, dynamic>>? items,
    Map<String, dynamic>? latestAlert,
    bool clearLatestAlert = false,
    bool? loading,
  }) {
    return PushInboxState(
      items: items ?? this.items,
      latestAlert: clearLatestAlert ? null : (latestAlert ?? this.latestAlert),
      loading: loading ?? this.loading,
    );
  }
}

class PushInboxNotifier extends StateNotifier<PushInboxState> {
  PushInboxNotifier(
    this._ref, {
    bool deliverNative = true,
  })  : _deliverNative = deliverNative,
        super(const PushInboxState());

  final Ref _ref;
  final bool _deliverNative;
  Timer? _foregroundTimer;

  FitLifeRepository get _repo => _ref.read(fitLifeRepositoryProvider);

  Future<void> refresh({bool silent = true}) async {
    final auth = _ref.read(authProvider);
    if (!auth.isAuthenticated) return;
    if (!silent) state = state.copyWith(loading: true);
    try {
      final list = await _repo.getNotifications();
      List<Map<String, dynamic>> newlyDelivered = const [];
      if (_deliverNative) {
        newlyDelivered =
            await LocalNotificationService().deliverUnreadPushes(list);
      }
      if (!mounted) return;
      state = state.copyWith(
        items: list,
        loading: false,
        latestAlert: newlyDelivered.isNotEmpty ? newlyDelivered.first : null,
      );
    } catch (_) {
      if (mounted && !silent) {
        state = state.copyWith(loading: false);
      }
    }
  }

  /// Foreground-only 60s sync; stops cleanly when app goes to background to save phone battery.
  void startForegroundSync() {
    _foregroundTimer?.cancel();
    refresh();
    _foregroundTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      refresh();
    });
  }

  void pauseForegroundSync() {
    _foregroundTimer?.cancel();
    _foregroundTimer = null;
  }

  Future<void> sendTestPush() async {
    await _repo.sendTestPush();
    await refresh(silent: false);
  }

  Future<void> markRead(int id) async {
    await _repo.markNotificationRead(id);
    if (!mounted) return;
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item['id'] == id) {...item, 'status': 'read'} else item,
      ],
      clearLatestAlert: true,
    );
  }

  Future<void> markAllRead() async {
    await _repo.markAllNotificationsRead();
    if (!mounted) return;
    state = state.copyWith(
      items: [
        for (final item in state.items) {...item, 'status': 'read'},
      ],
      clearLatestAlert: true,
    );
  }

  void dismissAlertBanner() {
    state = state.copyWith(clearLatestAlert: true);
  }

  @override
  void dispose() {
    _foregroundTimer?.cancel();
    super.dispose();
  }
}

final pushInboxProvider =
    StateNotifierProvider<PushInboxNotifier, PushInboxState>((ref) {
  return PushInboxNotifier(ref);
});
