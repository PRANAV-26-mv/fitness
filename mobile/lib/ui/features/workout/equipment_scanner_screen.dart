import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/trainer_voice_service.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/web_layout.dart';
import '../../core/fitlife_providers.dart';

class EquipmentScannerScreen extends ConsumerStatefulWidget {
  const EquipmentScannerScreen({super.key});

  @override
  ConsumerState<EquipmentScannerScreen> createState() =>
      _EquipmentScannerScreenState();
}

class _EquipmentScannerScreenState
    extends ConsumerState<EquipmentScannerScreen> {
  final _picker = ImagePicker();
  final _hintCtrl = TextEditingController();
  bool _scanning = false;
  Map<String, dynamic>? _result;
  String? _error;

  static const _quickItems = [
    ('Dumbbell', Icons.fitness_center_rounded),
    ('Treadmill', Icons.directions_run_rounded),
    ('Kettlebell', Icons.sports_handball_rounded),
    ('Barbell', Icons.line_weight_rounded),
    ('Band', Icons.linear_scale_rounded),
    ('Cycle', Icons.pedal_bike_rounded),
    ('Skipping Rope', Icons.bolt_rounded),
    ('Yoga Mat', Icons.self_improvement_rounded),
  ];

  @override
  void dispose() {
    _hintCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanWithPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 80,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await _runScan(
        bytes: bytes,
        filename: picked.name,
        hint: _hintCtrl.text.trim(),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Camera unavailable: $e');
    }
  }

  Future<void> _runScan({
    List<int>? bytes,
    String filename = 'equipment.jpg',
    String? hint,
  }) async {
    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      final res = await ref.read(fitLifeRepositoryProvider).scanEquipment(
            bytes: bytes,
            filename: filename,
            hint: hint,
          );
      if (mounted) {
        setState(() {
          _result = res;
          _scanning = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not scan equipment. Try again.';
          _scanning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = _result;
    final isWeb = useWebsiteLayout(context);

    final scannerColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          tintColor: FitTokens.hydrationCyan,
          accentBorder: FitTokens.hydrationCyan.withValues(alpha: 0.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.qr_code_scanner_rounded,
                      color: FitTokens.hydrationCyan, size: 28),
                  const SizedBox(width: FitTokens.s12),
                  Expanded(
                    child: Text(
                      'Scan Equipment',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FitTokens.s8),
              Text(
                'See features, workouts & calorie burn in one tap.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: FitTokens.s12),
              TextField(
                controller: _hintCtrl,
                decoration: const InputDecoration(
                  labelText: 'Equipment Name (Optional)',
                  hintText: 'e.g. Dumbbell, Treadmill, Cycle',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onSubmitted: (v) =>
                    v.trim().isEmpty ? null : _runScan(hint: v.trim()),
              ),
              const SizedBox(height: FitTokens.s12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _scanning
                          ? null
                          : () => _scanWithPhoto(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: const Text('Camera Scan'),
                    ),
                  ),
                  const SizedBox(width: FitTokens.s8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _scanning
                          ? null
                          : () => _scanWithPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Gallery'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: FitTokens.s16),
        Text('Quick Tap Equipment',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: FitTokens.s8),
        Wrap(
          spacing: FitTokens.s8,
          runSpacing: FitTokens.s8,
          children: _quickItems
              .map(
                (item) => GlassPill(
                  icon: item.$2,
                  label: item.$1,
                  accentColor: FitTokens.electricLime,
                  onTap: _scanning
                      ? null
                      : () {
                          _hintCtrl.text = item.$1;
                          _runScan(hint: item.$1);
                        },
                ),
              )
              .toList(),
        ),
      ],
    );

    final resultColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_scanning)
          const Padding(
            padding: EdgeInsets.all(FitTokens.s24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          GlassCard(
            accentBorder: FitTokens.coralAlert.withValues(alpha: 0.5),
            child: Text(_error!,
                style: const TextStyle(color: FitTokens.coralAlert)),
          )
        else if (res != null) ...[
          GlassCard(
            tintColor: FitTokens.electricLime,
            accentBorder: FitTokens.electricLime.withValues(alpha: 0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        res['equipment_name'] as String? ?? 'Equipment',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    GlassPill(
                      label: '${res['category'] ?? 'Fitness'}',
                      accentColor: FitTokens.softViolet,
                    ),
                  ],
                ),
                const SizedBox(height: FitTokens.s16),
                Text('Single Equipment Calorie Burn',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: FitTokens.s8),
                Row(
                  children: [
                    _CalorieBox(
                      label: '10 min',
                      value: '${res['calories_per_10min'] ?? 60} kcal',
                      color: FitTokens.recoveryAmber,
                    ),
                    const SizedBox(width: FitTokens.s8),
                    _CalorieBox(
                      label: '30 min',
                      value: '${res['calories_per_30min'] ?? 180} kcal',
                      color: FitTokens.electricLime,
                    ),
                    const SizedBox(width: FitTokens.s8),
                    _CalorieBox(
                      label: 'Per Set',
                      value: '${res['calories_per_set'] ?? 12} kcal',
                      color: FitTokens.hydrationCyan,
                    ),
                  ],
                ),
                const SizedBox(height: FitTokens.s16),
                Text('Key Features',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: FitTokens.s8),
                ...((res['features'] as List? ?? const []).map(
                  (f) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded,
                            size: 16, color: FitTokens.emeraldSuccess),
                        const SizedBox(width: 8),
                        Expanded(child: Text('$f')),
                      ],
                    ),
                  ),
                )),
                if (res['trainer_good_words'] != null) ...[
                  const SizedBox(height: FitTokens.s12),
                  GlassCard(
                    tintColor: FitTokens.softViolet,
                    padding: const EdgeInsets.all(FitTokens.s12),
                    child: Row(
                      children: [
                        const Icon(Icons.record_voice_over_rounded,
                            color: FitTokens.softViolet),
                        const SizedBox(width: FitTokens.s8),
                        Expanded(
                          child: Text('${res['trainer_good_words']}'),
                        ),
                        IconButton(
                          tooltip: 'Hear Trainer',
                          icon: const Icon(Icons.volume_up_rounded),
                          onPressed: () => ref
                              .read(trainerVoiceProvider.notifier)
                              .speakText('${res['trainer_good_words']}'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: FitTokens.s16),
          Text('Workouts To Do',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: FitTokens.s8),
          ...((res['workouts_to_do'] as List? ?? const []).map((w) {
            final item = Map<String, dynamic>.from(w as Map);
            return Padding(
              padding: const EdgeInsets.only(bottom: FitTokens.s8),
              child: GlassCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${item['name']}',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text('${item['how_to']}',
                              style: Theme.of(context).textTheme.bodyMedium),
                          const SizedBox(height: 6),
                          Text(
                            '${item['sets_reps']} • ~${item['calories_est']} kcal',
                            style: const TextStyle(
                              color: FitTokens.electricLime,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hear Steps',
                      icon: const Icon(Icons.volume_up_rounded),
                      onPressed: () => ref
                          .read(trainerVoiceProvider.notifier)
                          .speakText(
                              '${item['name']}. ${item['how_to']} Do ${item['sets_reps']}.'),
                    ),
                  ],
                ),
              ),
            );
          })),
        ] else if (isWeb)
          GlassCard(
            padding: const EdgeInsets.all(FitTokens.s24),
            child: Column(
              children: [
                const Icon(Icons.fitness_center_rounded,
                    size: 40, color: FitTokens.hydrationCyan),
                const SizedBox(height: FitTokens.s12),
                Text('Pick an Equipment Item',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Choose a quick tag or upload a photo to view features, workouts & calorie burn.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
      ],
    );

    return GlassBackdrop.ensure(
      context: context,
      child: Scaffold(
        appBar: AppBar(title: const Text('Equipment Scanner')),
        body: isWeb
            ? SingleChildScrollView(
                child: WebPageContainer(
                  maxWidth: 1120,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: scannerColumn),
                      const SizedBox(width: FitTokens.s24),
                      Expanded(flex: 6, child: resultColumn),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(FitTokens.s16),
                children: [
                  scannerColumn,
                  const SizedBox(height: FitTokens.s16),
                  resultColumn,
                ],
              ),
      ),
    );
  }
}

class _CalorieBox extends StatelessWidget {
  const _CalorieBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(FitTokens.r12),
          border: Border.all(color: color.withValues(alpha: 0.38)),
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 13.5, color: color)),
            const SizedBox(height: 2),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
