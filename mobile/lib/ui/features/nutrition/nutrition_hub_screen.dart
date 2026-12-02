import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../../core/widgets/state_views.dart';
import '../../core/fitlife_providers.dart';
import '../auth/auth_provider.dart';

class NutritionHubScreen extends ConsumerStatefulWidget {
  const NutritionHubScreen({super.key});

  @override
  ConsumerState<NutritionHubScreen> createState() => _NutritionHubScreenState();
}

class _NutritionHubScreenState extends ConsumerState<NutritionHubScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _foods = [];
  Map<String, dynamic>? _mealPlan;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    final repo = ref.read(fitLifeRepositoryProvider);
    final foods = await repo.searchFoods('');
    final plan = await repo.getTodayMealPlan();
    if (mounted) {
      setState(() {
        _foods = foods;
        _mealPlan = plan;
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openScanner() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    final bytes = picked != null ? await picked.readAsBytes() : <int>[];
    final hintCtrl = TextEditingController();

    if (!mounted) return;
    final scan = await ref.read(fitLifeRepositoryProvider).scanFoodPhoto(
          bytes: bytes,
          filename: picked?.name ?? 'meal.jpg',
          hint: hintCtrl.text,
        );
    if (!mounted) return;

    final nameCtrl = TextEditingController(text: scan['food_type'] as String);
    final calCtrl =
        TextEditingController(text: '${scan['calories']}');
    final servingsCtrl = TextEditingController(text: '1.0');
    String mealType = 'lunch';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('AI Food Scanner Result'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Confidence: ${((scan['confidence'] as num) * 100).round()}% (${scan['provider']})',
                  style: const TextStyle(
                      color: FitTokens.electricLime,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(scan['uncertainty_note'] as String,
                    style: const TextStyle(fontSize: 12)),
                const SizedBox(height: FitTokens.s12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Food Name (Editable)'),
                ),
                const SizedBox(height: FitTokens.s8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: servingsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Servings'),
                      ),
                    ),
                    const SizedBox(width: FitTokens.s8),
                    Expanded(
                      child: TextField(
                        controller: calCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Calories/srv'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FitTokens.s8),
                DropdownButtonFormField<String>(
                  initialValue: mealType,
                  decoration: const InputDecoration(labelText: 'Meal Slot'),
                  items: const [
                    DropdownMenuItem(value: 'breakfast', child: Text('Breakfast')),
                    DropdownMenuItem(value: 'lunch', child: Text('Lunch')),
                    DropdownMenuItem(value: 'dinner', child: Text('Dinner')),
                    DropdownMenuItem(value: 'snack', child: Text('Snack')),
                  ],
                  onChanged: (v) => setD(() => mealType = v ?? 'lunch'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                await ref.read(fitLifeRepositoryProvider).logMeal({
                  'meal_type': mealType,
                  'food_name': nameCtrl.text.trim(),
                  'servings': double.tryParse(servingsCtrl.text) ?? 1.0,
                  'portion_description': scan['portion_size'],
                  'calories': double.tryParse(calCtrl.text) ?? 200,
                  'protein_g': scan['protein_g'],
                  'carbs_g': scan['carbs_g'],
                  'fat_g': scan['fat_g'],
                  'fiber_g': scan['fiber_g'],
                  'source': 'ai_scan',
                  'scan_confidence': scan['confidence'],
                });
                ref.invalidate(nutritionSummaryProvider);
                ref.invalidate(dashboardProvider);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Confirm & Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _quickLogFood(Map<String, dynamic> food) async {
    await ref.read(fitLifeRepositoryProvider).logMeal({
      'food_item_id': food['id'],
      'meal_type': 'lunch',
      'food_name': food['name'],
      'servings': 1.0,
      'portion_description': food['serving_label'],
      'calories': food['calories'],
      'protein_g': food['protein_g'],
      'carbs_g': food['carbs_g'],
      'fat_g': food['fat_g'],
      'fiber_g': food['fiber_g'],
      'source': 'manual',
    });
    ref.invalidate(nutritionSummaryProvider);
    ref.invalidate(dashboardProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logged ${food['name']}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    if (user != null && !user.hasFeature('nutrition_scanner')) {
      return Scaffold(
        appBar: AppBar(title: const Text('Nutrition')),
        body: const FeaturePausedView(featureName: 'Nutrition'),
      );
    }
    final summaryAsync = ref.watch(nutritionSummaryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nutrition'),
        actions: [
          FilledButton.icon(
            onPressed: _openScanner,
            icon: const Icon(Icons.camera_alt_rounded, size: 18),
            label: const Text('Scan Food'),
          ),
          const SizedBox(width: FitTokens.s12),
        ],
      ),
      body: summaryAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(FitTokens.s16),
          child: FitSkeletonBox(height: 200),
        ),
        error: (err, _) => Center(
          child: FitErrorState(
            message: 'Failed to load nutrition: $err',
            onRetry: () => ref.invalidate(nutritionSummaryProvider),
          ),
        ),
        data: (summary) {
          final targets = Map<String, dynamic>.from(summary['targets'] as Map);
          final consumed = Map<String, dynamic>.from(summary['consumed'] as Map);
          final calPct = (consumed['calories'] as num) /
              ((targets['calories'] as num).clamp(1, 10000));
          return ListView(
            padding: const EdgeInsets.all(FitTokens.s16),
            children: [
              GlassCard(
                child: Row(
                  children: [
                    AnimatedProgressRing(
                      progress: calPct.toDouble(),
                      size: 86,
                      strokeWidth: 9,
                      color: FitTokens.electricLime,
                      center: Text(
                        '${(consumed['calories'] as num).round()}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: FitTokens.s16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Target ${(targets['calories'] as num).round()} kcal',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'P: ${(consumed['protein_g'] as num).round()}/${(targets['protein_g'] as num).round()}g • '
                            'C: ${(consumed['carbs_g'] as num).round()}/${(targets['carbs_g'] as num).round()}g • '
                            'F: ${(consumed['fat_g'] as num).round()}/${(targets['fat_g'] as num).round()}g',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Water: ${summary['water_ml']} / ${summary['water_target_ml']} ml',
                            style: const TextStyle(
                                color: FitTokens.hydrationCyan,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FitTokens.s16),
              if (_mealPlan != null) ...[
                GlassCard(
                  accentBorder: FitTokens.softViolet.withValues(alpha: 0.4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Budget Meal Plan (₹${_mealPlan!['estimated_total_cost_inr']})',
                              style: Theme.of(context).textTheme.titleMedium),
                          TextButton(
                            onPressed: () async {
                              final updated = await ref
                                  .read(fitLifeRepositoryProvider)
                                  .generateMealPlan(budgetInr: 220);
                              setState(() => _mealPlan = updated);
                            },
                            child: const Text('Regenerate'),
                          ),
                        ],
                      ),
                      Text(
                        'Grocery List: ${(_mealPlan!['grocery_list'] as List).take(8).join(', ')}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _mealPlan!['safety_note'] as String? ?? '',
                        style: const TextStyle(
                            fontSize: 11.5, color: FitTokens.recoveryAmber),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: FitTokens.s16),
              ],
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search Indian & global foods (Idli, Dosa, Paneer, Chicken...)',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.send_rounded),
                    onPressed: () async {
                      final res = await ref
                          .read(fitLifeRepositoryProvider)
                          .searchFoods(_searchCtrl.text);
                      setState(() => _foods = res);
                    },
                  ),
                ),
                onSubmitted: (q) async {
                  final res =
                      await ref.read(fitLifeRepositoryProvider).searchFoods(q);
                  setState(() => _foods = res);
                },
              ),
              const SizedBox(height: FitTokens.s12),
              ..._foods.map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: FitTokens.s8),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: FitTokens.s16, vertical: FitTokens.s12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(f['name'] as String,
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              Text(
                                '${f['serving_label']} • ${f['calories']} kcal • P ${f['protein_g']}g • ₹${f['estimated_cost_inr']}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline_rounded,
                              color: FitTokens.electricLime),
                          onPressed: () => _quickLogFood(f),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
