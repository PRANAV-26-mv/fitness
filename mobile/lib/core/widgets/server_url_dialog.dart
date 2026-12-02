import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../network/api_client.dart';
import '../theme/fitlife_tokens.dart';

Future<void> showServerUrlDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _ServerUrlDialog(),
  );
}

class _ServerUrlDialog extends StatefulWidget {
  const _ServerUrlDialog();

  @override
  State<_ServerUrlDialog> createState() => _ServerUrlDialogState();
}

class _ServerUrlDialogState extends State<_ServerUrlDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: ApiConfig.baseUrl);
  String? _statusText;
  bool? _isOk;
  bool _testing = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _statusText = null;
    });
    final url = _ctrl.text.trim().replaceAll(RegExp(r'/+$'), '');
    try {
      final res = await Dio(
        BaseOptions(connectTimeout: const Duration(seconds: 6)),
      ).get('$url/health');
      final data = res.data as Map;
      final ai = data['ai_providers'] as Map?;
      if (!mounted) return;
      setState(() {
        _testing = false;
        _isOk = res.statusCode == 200;
        _statusText =
            'Connected! Gemini active: ${ai?['gemini_configured'] == true}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _isOk = false;
        _statusText = 'Connection failed: $e';
      });
    }
  }

  Future<void> _save() async {
    final raw = _ctrl.text.trim();
    if (!raw.startsWith('http://') && !raw.startsWith('https://')) {
      setState(() {
        _isOk = false;
        _statusText = 'URL must start with http:// or https://';
      });
      return;
    }
    await ApiConfig.setBaseUrl(raw);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Backend Server URL'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your cloud, Cloudflare/ngrok tunnel, USB (127.0.0.1), or LAN server URL.',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: FitTokens.s12),
            TextField(
              controller: _ctrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Server URL',
                hintText: 'https://your-backend-url.com',
              ),
            ),
            const SizedBox(height: FitTokens.s12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('USB (127.0.0.1)'),
                  onPressed: () => _ctrl.text = 'http://127.0.0.1:8000',
                ),
                ActionChip(
                  label: const Text('Emulator (10.0.2.2)'),
                  onPressed: () => _ctrl.text = 'http://10.0.2.2:8000',
                ),
              ],
            ),
            if (_statusText != null) ...[
              const SizedBox(height: FitTokens.s12),
              Text(
                _statusText!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _isOk == true
                      ? FitTokens.emeraldSuccess
                      : FitTokens.coralAlert,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await ApiConfig.resetBaseUrl();
            _ctrl.text = ApiConfig.baseUrl;
            if (!mounted) return;
            setState(() {
              _statusText = 'Reset to default (${ApiConfig.baseUrl})';
              _isOk = true;
            });
          },
          child: const Text('Reset'),
        ),
        OutlinedButton(
          onPressed: _testing ? null : _testConnection,
          child: Text(_testing ? 'Testing...' : 'Test'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
