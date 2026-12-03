import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalNotificationService {
  static final LocalNotificationService _instance =
      LocalNotificationService._internal();
  factory LocalNotificationService() => _instance;
  LocalNotificationService._internal();

  static const _deliveredKey = 'fitlife_delivered_push_ids';
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) {
      _initialized = true;
      return;
    }
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );
    await _plugin.initialize(initSettings);
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
    _initialized = true;
  }

  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'fitlife_reminders',
        'FitLife Alerts & Reminders',
        channelDescription:
            'Push broadcasts, Super Admin alerts, workout & hydration nudges',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    await _plugin.show(id, title, body, details);
  }

  /// Shows newly received unread push notifications once per notification ID.
  Future<List<Map<String, dynamic>>> deliverUnreadPushes(
    List<Map<String, dynamic>> items,
  ) async {
    final newlyDelivered = <Map<String, dynamic>>[];
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = (prefs.getStringList(_deliveredKey) ?? const []).toSet();
      var changed = false;

      for (final item in items) {
        final id = item['id'];
        final isUnread = item['status'] == 'unread';
        if (id == null || !isUnread) continue;
        final idStr = '$id';
        if (seen.contains(idStr)) continue;

        seen.add(idStr);
        changed = true;
        newlyDelivered.add(item);

        if (!kIsWeb) {
          await showImmediate(
            id: (id is int ? id : int.tryParse(idStr) ?? 1) % 100000,
            title: item['title'] as String? ?? 'FitLife AI',
            body: item['body'] as String? ?? '',
          );
        }
      }

      if (changed) {
        final trimmed = seen.length > 100
            ? seen.toList().sublist(seen.length - 100)
            : seen.toList();
        await prefs.setStringList(_deliveredKey, trimmed);
      }
    } catch (_) {}
    return newlyDelivered;
  }
}
