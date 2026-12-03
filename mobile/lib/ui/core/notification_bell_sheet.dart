import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/push_inbox_provider.dart';
import '../../core/theme/fitlife_tokens.dart';
import '../../core/widgets/glass_card.dart';

class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(pushInboxProvider);
    final unread = inbox.unreadCount;

    return IconButton(
      tooltip: 'Notifications',
      onPressed: () => showNotificationsSheet(context, ref),
      icon: unread > 0
          ? Badge.count(
              count: unread,
              backgroundColor: FitTokens.coralAlert,
              child: const Icon(Icons.notifications_active_rounded),
            )
          : const Icon(Icons.notifications_none_rounded),
    );
  }
}

Future<void> showNotificationsSheet(BuildContext context, WidgetRef ref) {
  ref.read(pushInboxProvider.notifier).refresh(silent: false);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _NotificationsInboxSheet(),
  );
}

class _NotificationsInboxSheet extends ConsumerWidget {
  const _NotificationsInboxSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(pushInboxProvider);
    final notifier = ref.read(pushInboxProvider.notifier);

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      builder: (context, scrollCtrl) => GlassCard(
        useBlur: true,
        blurSigma: 14,
        borderRadius: FitTokens.r24,
        accentBorder: FitTokens.hydrationCyan.withValues(alpha: 0.4),
        padding: const EdgeInsets.all(FitTokens.s20),
        child: ListView(
          controller: scrollCtrl,
          children: [
            Row(
              children: [
                const Icon(Icons.notifications_active_rounded,
                    color: FitTokens.hydrationCyan),
                const SizedBox(width: FitTokens.s8),
                Expanded(
                  child: Text('Notifications',
                      style: Theme.of(context).textTheme.titleLarge),
                ),
                TextButton(
                  onPressed: notifier.sendTestPush,
                  child: const Text('Test Push'),
                ),
                if (inbox.unreadCount > 0)
                  TextButton(
                    onPressed: notifier.markAllRead,
                    child: const Text('Mark Read'),
                  ),
              ],
            ),
            const SizedBox(height: FitTokens.s12),
            if (inbox.loading && inbox.items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(FitTokens.s24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (inbox.items.isEmpty)
              const GlassCard(
                child: Text('No push notifications yet. Tap "Test Push" above to try!'),
              )
            else
              ...inbox.items.map((n) {
                final unread = n['status'] == 'unread';
                return Padding(
                  padding: const EdgeInsets.only(bottom: FitTokens.s8),
                  child: GlassCard(
                    tintColor: unread ? FitTokens.electricLime : null,
                    accentBorder: unread
                        ? FitTokens.electricLime.withValues(alpha: 0.45)
                        : null,
                    onTap: () {
                      final id = n['id'];
                      if (id is int && unread) {
                        notifier.markRead(id);
                      }
                    },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          unread
                              ? Icons.mark_chat_unread_rounded
                              : Icons.notifications_outlined,
                          color: unread
                              ? FitTokens.electricLime
                              : FitTokens.textSecondaryDark,
                        ),
                        const SizedBox(width: FitTokens.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${n['title']}',
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              const SizedBox(height: 2),
                              Text('${n['body']}',
                                  style:
                                      Theme.of(context).textTheme.bodyMedium),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
