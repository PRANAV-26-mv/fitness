import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/server_url_dialog.dart';
import 'auth_provider.dart';

class ServiceStoppedScreen extends ConsumerStatefulWidget {
  const ServiceStoppedScreen({super.key});

  @override
  ConsumerState<ServiceStoppedScreen> createState() =>
      _ServiceStoppedScreenState();
}

class _ServiceStoppedScreenState extends ConsumerState<ServiceStoppedScreen> {
  bool _checking = false;

  Future<void> _recheck() async {
    setState(() => _checking = true);
    try {
      final res = await ref.read(apiClientProvider).raw.get('/health');
      final data = res.data as Map;
      if (data['service_enabled'] != false) {
        ref.read(serviceBlockedMessageProvider.notifier).state = null;
        if (mounted) {
          final auth = ref.read(authProvider);
          context.go(auth.isAuthenticated ? '/home' : '/welcome');
        }
      } else {
        ref.read(serviceBlockedMessageProvider.notifier).state =
            data['maintenance_message']?.toString() ??
                'Service is currently paused.';
      }
    } catch (_) {
      // Keep locked if unreachable or still paused
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final msg = ref.watch(serviceBlockedMessageProvider) ??
        'FitLife AI is temporarily paused for an app update. Please try again shortly.';

    return GlassBackdrop.ensure(
      context: context,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          actions: [
            IconButton(
              tooltip: 'Server URL',
              icon: const Icon(Icons.dns_outlined),
              onPressed: () => showServerUrlDialog(context),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(FitTokens.s24),
                child: GlassCard(
                  tintColor: FitTokens.coralAlert,
                  blurSigma: 24,
                  accentBorder: FitTokens.coralAlert.withValues(alpha: 0.55),
                  padding: const EdgeInsets.all(FitTokens.s24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.pause_circle_outline_rounded,
                      size: 64,
                      color: FitTokens.coralAlert,
                    ),
                    const SizedBox(height: FitTokens.s16),
                    Text(
                      'App Service Paused',
                      style: Theme.of(context).textTheme.headlineMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: FitTokens.s12),
                    Text(
                      msg,
                      style: Theme.of(context).textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: FitTokens.s24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _checking ? null : _recheck,
                        icon: _checking
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded),
                        label: const Text('Check Service Status'),
                      ),
                    ),
                    const SizedBox(height: FitTokens.s12),
                    TextButton(
                      onPressed: () async {
                        await ref.read(authProvider.notifier).logout();
                        ref.read(serviceBlockedMessageProvider.notifier).state =
                            null;
                        if (context.mounted) context.go('/auth?mode=login');
                      },
                      child: const Text('Sign In as Super Admin'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}
