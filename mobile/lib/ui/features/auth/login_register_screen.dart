import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/server_url_dialog.dart';
import 'auth_provider.dart';

class LoginRegisterScreen extends ConsumerStatefulWidget {
  const LoginRegisterScreen({super.key, this.initialRegister = false});

  final bool initialRegister;

  @override
  ConsumerState<LoginRegisterScreen> createState() =>
      _LoginRegisterScreenState();
}

class _LoginRegisterScreenState extends ConsumerState<LoginRegisterScreen> {
  late bool _isRegister = widget.initialRegister;
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String _lang = 'en';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(authProvider.notifier);
    final ok = _isRegister
        ? await notifier.register(
            email: _emailCtrl.text.trim(),
            password: _passCtrl.text,
            fullName: _nameCtrl.text.trim(),
            language: _lang,
          )
        : await notifier.login(
            _emailCtrl.text.trim(),
            _passCtrl.text,
          );
    if (!mounted || !ok) return;
    final user = ref.read(authProvider).user!;
    context.go(user.onboardingCompleted ? '/home' : '/onboarding');
  }

  Future<void> _showForgotPassword() async {
    final emailCtrl = TextEditingController(text: _emailCtrl.text.trim());
    final codeCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    String? devCode;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Reset Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Account Email'),
              ),
              if (devCode != null) ...[
                const SizedBox(height: FitTokens.s12),
                Text('Dev Reset Code: $devCode',
                    style: const TextStyle(color: FitTokens.electricLime)),
                const SizedBox(height: FitTokens.s8),
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(labelText: '6-digit Code'),
                ),
                const SizedBox(height: FitTokens.s8),
                TextField(
                  controller: newPassCtrl,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'New Password (8+ chars)'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            if (devCode == null)
              FilledButton(
                onPressed: () async {
                  final code = await ref
                      .read(authRepositoryProvider)
                      .requestPasswordReset(emailCtrl.text.trim());
                  setStateDialog(() {
                    devCode = code ?? 'Check email';
                    if (code != null) codeCtrl.text = code;
                  });
                },
                child: const Text('Request Code'),
              )
            else
              FilledButton(
                onPressed: () async {
                  await ref.read(authRepositoryProvider).confirmPasswordReset(
                        email: emailCtrl.text.trim(),
                        code: codeCtrl.text.trim(),
                        newPassword: newPassCtrl.text,
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Update Password'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    final ok = await ref.read(authProvider.notifier).loginWithGoogle();
    if (!mounted || !ok) return;
    final user = ref.read(authProvider).user!;
    context.go(user.onboardingCompleted ? '/home' : '/onboarding');
  }

  void _showOAuthNotice(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$provider Sign-In requires configuring OAuth credentials in backend .env (see README). Use email/password or Google Sign-In!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    return GlassBackdrop.ensure(
      context: context,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.go('/welcome'),
          ),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(FitTokens.s24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: GlassCard(
                  blurSigma: 24,
                  accentBorder: FitTokens.softViolet.withValues(alpha: 0.35),
                  padding: const EdgeInsets.all(FitTokens.s24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _isRegister ? 'Create your FitLife AI account' : 'Welcome back',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: FitTokens.s8),
                      Text(
                        _isRegister
                            ? 'Personalize your fitness, nutrition & daily intelligence schedule.'
                            : 'Sign in to sync your workouts, nutrition & schedule.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: FitTokens.s24),
                      if (_isRegister) ...[
                        TextFormField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Full Name',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                          validator: (v) =>
                              (v == null || v.trim().length < 2) ? 'Enter your name' : null,
                        ),
                        const SizedBox(height: FitTokens.s16),
                      ],
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email Address',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (v) =>
                            (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                      ),
                      const SizedBox(height: FitTokens.s16),
                      TextFormField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          prefixIcon: Icon(Icons.lock_outline_rounded),
                        ),
                        validator: (v) =>
                            (v == null || v.length < 8) ? 'Minimum 8 characters' : null,
                      ),
                      if (_isRegister) ...[
                        const SizedBox(height: FitTokens.s16),
                        DropdownButtonFormField<String>(
                          initialValue: _lang,
                          decoration: const InputDecoration(
                            labelText: 'Preferred Language',
                            prefixIcon: Icon(Icons.translate_rounded),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'en', child: Text('English')),
                            DropdownMenuItem(value: 'ta', child: Text('தமிழ் (Tamil)')),
                          ],
                          onChanged: (v) => setState(() => _lang = v ?? 'en'),
                        ),
                      ],
                      if (!_isRegister)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _showForgotPassword,
                            child: const Text('Forgot password?'),
                          ),
                        ),
                      if (auth.error != null) ...[
                        const SizedBox(height: FitTokens.s12),
                        Text(
                          auth.error!,
                          style: const TextStyle(color: FitTokens.coralAlert),
                        ),
                      ],
                      const SizedBox(height: FitTokens.s16),
                      FilledButton(
                        onPressed: auth.isLoading ? null : _submit,
                        child: auth.isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(_isRegister ? 'Create Account' : 'Sign In'),
                      ),
                      const SizedBox(height: FitTokens.s16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: auth.isLoading ? null : _signInWithGoogle,
                              icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
                              label: const Text('Google'),
                            ),
                          ),
                          const SizedBox(width: FitTokens.s12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _showOAuthNotice('Apple'),
                              icon: const Icon(Icons.apple_rounded, size: 20),
                              label: const Text('Apple'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: FitTokens.s12),
                      TextButton(
                        onPressed: () =>
                            setState(() => _isRegister = !_isRegister),
                        child: Text(
                          _isRegister
                              ? 'Already have an account? Sign In'
                              : 'New to FitLife AI? Create Account',
                        ),
                      ),
                    ],
                  ),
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
