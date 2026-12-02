import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/fitlife_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../auth/auth_provider.dart';

class OnboardingWizardScreen extends ConsumerStatefulWidget {
  const OnboardingWizardScreen({super.key});

  @override
  ConsumerState<OnboardingWizardScreen> createState() =>
      _OnboardingWizardScreenState();
}

class _OnboardingWizardScreenState
    extends ConsumerState<OnboardingWizardScreen> {
  int _step = 0;

  final _ageCtrl = TextEditingController(text: '23');
  final _heightCtrl = TextEditingController(text: '170');
  final _weightCtrl = TextEditingController(text: '68');
  final _budgetCtrl = TextEditingController(text: '250');
  final _allergiesCtrl = TextEditingController();
  final _injuriesCtrl = TextEditingController();

  String _fitnessLevel = 'beginner';
  final Set<String> _goals = {'general_fitness'};
  String _location = 'home';
  final Set<String> _equipment = {'mat'};
  int _durationMin = 30;
  String _preferredTime = 'morning';
  String _dietary = 'balanced';
  String _activityLevel = 'moderate';
  String _wakeTime = '06:30';
  String _bedTime = '22:30';
  final Set<String> _limitations = {};
  bool _includeCollegeOrWork = true;
  String _routineCategory = 'college';
  String _routineStart = '09:00:00';
  String _routineEnd = '16:00:00';
  bool _notifyWorkout = true;
  bool _notifyWater = true;
  bool _notifyMeals = true;

  @override
  void dispose() {
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _budgetCtrl.dispose();
    _allergiesCtrl.dispose();
    _injuriesCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final allergies = _allergiesCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final routines = <Map<String, dynamic>>[];
    if (_includeCollegeOrWork) {
      routines.add({
        'title': _routineCategory == 'college'
            ? 'College Schedule'
            : _routineCategory == 'work'
                ? 'Work Schedule'
                : 'Focused Study Block',
        'category': _routineCategory,
        'start_time': _routineStart,
        'end_time': _routineEnd,
        'days_of_week': [0, 1, 2, 3, 4],
        'is_fixed': true,
        'priority': 1,
      });
    }

    final ok = await ref.read(authProvider.notifier).completeOnboarding({
      'age': int.tryParse(_ageCtrl.text) ?? 23,
      'height_cm': double.tryParse(_heightCtrl.text) ?? 170,
      'weight_kg': double.tryParse(_weightCtrl.text) ?? 68,
      'fitness_level': _fitnessLevel,
      'fitness_goals': _goals.toList(),
      'workout_location': _location,
      'available_equipment': _equipment.toList(),
      'workout_duration_min': _durationMin,
      'preferred_exercise_time': _preferredTime,
      'dietary_preference': _dietary,
      'food_allergies': allergies,
      'daily_food_budget_inr': double.tryParse(_budgetCtrl.text) ?? 250,
      'sleep_schedule_bed': _bedTime,
      'sleep_schedule_wake': _wakeTime,
      'activity_level': _activityLevel,
      'exercise_limitations': _limitations.toList(),
      'injuries_or_restrictions':
          _injuriesCtrl.text.trim().isEmpty ? null : _injuriesCtrl.text.trim(),
      'notification_preferences': {
        'workout': _notifyWorkout,
        'water': _notifyWater,
        'breakfast': _notifyMeals,
        'lunch': _notifyMeals,
        'dinner': _notifyMeals,
        'sleep': true,
        'daily_review': true,
      },
      'routines': routines,
    });
    if (ok && mounted) {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final titles = [
      'Body & Baseline',
      'Goals & Experience',
      'Training Setup',
      'Nutrition & Sleep',
      'Routine & Safety',
    ];
    return Scaffold(
      appBar: AppBar(title: Text('Step ${_step + 1}/5 • ${titles[_step]}')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: (_step + 1) / 5,
                  minHeight: 4,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(FitTokens.s20),
                    child: GlassCard(
                      padding: const EdgeInsets.all(FitTokens.s20),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: KeyedSubtree(
                          key: ValueKey(_step),
                          child: _buildStepBody(),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(FitTokens.s16),
                  child: Row(
                    children: [
                      if (_step > 0)
                        OutlinedButton(
                          onPressed: () => setState(() => _step--),
                          child: const Text('Back'),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: auth.isLoading
                            ? null
                            : (_step < 4
                                ? () => setState(() => _step++)
                                : _finish),
                        child: auth.isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(_step < 4 ? 'Continue' : 'Build My AI Plan'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody() {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Body Metrics & Activity', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: FitTokens.s16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ageCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Age'),
                  ),
                ),
                const SizedBox(width: FitTokens.s12),
                Expanded(
                  child: TextField(
                    controller: _heightCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Height (cm)'),
                  ),
                ),
                const SizedBox(width: FitTokens.s12),
                Expanded(
                  child: TextField(
                    controller: _weightCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Weight (kg)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: FitTokens.s16),
            DropdownButtonFormField<String>(
              initialValue: _activityLevel,
              decoration: const InputDecoration(labelText: 'Daily Activity Level'),
              items: const [
                DropdownMenuItem(value: 'sedentary', child: Text('Sedentary (mostly seated)')),
                DropdownMenuItem(value: 'light', child: Text('Lightly Active')),
                DropdownMenuItem(value: 'moderate', child: Text('Moderately Active')),
                DropdownMenuItem(value: 'active', child: Text('Very Active')),
              ],
              onChanged: (v) => setState(() => _activityLevel = v ?? 'moderate'),
            ),
          ],
        );
      case 1:
        const goalOptions = {
          'weight_management': 'Weight Management',
          'muscle_building': 'Muscle Building',
          'strength': 'Strength',
          'endurance': 'Endurance',
          'general_fitness': 'General Fitness',
          'flexibility': 'Flexibility',
          'healthy_lifestyle': 'Healthy Lifestyle',
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Fitness Level', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: FitTokens.s12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'beginner', label: Text('Beginner')),
                ButtonSegment(value: 'intermediate', label: Text('Intermediate')),
                ButtonSegment(value: 'advanced', label: Text('Advanced')),
              ],
              selected: {_fitnessLevel},
              onSelectionChanged: (s) => setState(() => _fitnessLevel = s.first),
            ),
            const SizedBox(height: FitTokens.s20),
            Text('Select Your Fitness Goals', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: FitTokens.s12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: goalOptions.entries.map((entry) {
                final selected = _goals.contains(entry.key);
                return FilterChip(
                  label: Text(entry.value),
                  selected: selected,
                  onSelected: (val) => setState(() {
                    if (val) {
                      _goals.add(entry.key);
                    } else if (_goals.length > 1) {
                      _goals.remove(entry.key);
                    }
                  }),
                );
              }).toList(),
            ),
          ],
        );
      case 2:
        const eqOptions = ['mat', 'dumbbells', 'resistance_bands', 'pullup_bar', 'bench'];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Workout Location & Time', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: FitTokens.s12),
            DropdownButtonFormField<String>(
              initialValue: _location,
              decoration: const InputDecoration(labelText: 'Workout Location'),
              items: const [
                DropdownMenuItem(value: 'home', child: Text('Home')),
                DropdownMenuItem(value: 'gym', child: Text('Gym')),
                DropdownMenuItem(value: 'outdoor', child: Text('Outdoor')),
                DropdownMenuItem(value: 'hybrid', child: Text('Hybrid')),
              ],
              onChanged: (v) => setState(() => _location = v ?? 'home'),
            ),
            const SizedBox(height: FitTokens.s16),
            DropdownButtonFormField<String>(
              initialValue: _preferredTime,
              decoration: const InputDecoration(labelText: 'Preferred Exercise Time'),
              items: const [
                DropdownMenuItem(value: 'morning', child: Text('Morning')),
                DropdownMenuItem(value: 'afternoon', child: Text('Afternoon')),
                DropdownMenuItem(value: 'evening', child: Text('Evening')),
                DropdownMenuItem(value: 'flexible', child: Text('Flexible')),
              ],
              onChanged: (v) => setState(() => _preferredTime = v ?? 'morning'),
            ),
            const SizedBox(height: FitTokens.s16),
            Text('Workout Duration: $_durationMin min'),
            Slider(
              value: _durationMin.toDouble(),
              min: 15,
              max: 75,
              divisions: 4,
              label: '$_durationMin min',
              onChanged: (v) => setState(() => _durationMin = v.round()),
            ),
            const SizedBox(height: FitTokens.s12),
            const Text('Available Equipment'),
            const SizedBox(height: FitTokens.s8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: eqOptions.map((eq) {
                return FilterChip(
                  label: Text(eq.replaceAll('_', ' ')),
                  selected: _equipment.contains(eq),
                  onSelected: (val) => setState(() {
                    if (val) {
                      _equipment.add(eq);
                    } else {
                      _equipment.remove(eq);
                    }
                  }),
                );
              }).toList(),
            ),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nutrition & Sleep Schedule', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: FitTokens.s16),
            DropdownButtonFormField<String>(
              initialValue: _dietary,
              decoration: const InputDecoration(labelText: 'Dietary Preference'),
              items: const [
                DropdownMenuItem(value: 'balanced', child: Text('Balanced (Veg & Non-Veg)')),
                DropdownMenuItem(value: 'vegetarian', child: Text('Vegetarian')),
                DropdownMenuItem(value: 'eggetarian', child: Text('Eggetarian')),
                DropdownMenuItem(value: 'non_vegetarian', child: Text('Non-Vegetarian')),
                DropdownMenuItem(value: 'vegan', child: Text('Vegan')),
              ],
              onChanged: (v) => setState(() => _dietary = v ?? 'balanced'),
            ),
            const SizedBox(height: FitTokens.s12),
            TextField(
              controller: _allergiesCtrl,
              decoration: const InputDecoration(
                labelText: 'Food Allergies (comma separated, optional)',
                hintText: 'e.g. peanut, dairy',
              ),
            ),
            const SizedBox(height: FitTokens.s12),
            TextField(
              controller: _budgetCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Daily Food Budget (INR)'),
            ),
            const SizedBox(height: FitTokens.s16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _wakeTime,
                    decoration: const InputDecoration(labelText: 'Wake Time'),
                    items: const ['05:30', '06:00', '06:30', '07:00', '07:30', '08:00']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) => setState(() => _wakeTime = v ?? '06:30'),
                  ),
                ),
                const SizedBox(width: FitTokens.s12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _bedTime,
                    decoration: const InputDecoration(labelText: 'Bed Time'),
                    items: const ['21:30', '22:00', '22:30', '23:00', '23:30']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) => setState(() => _bedTime = v ?? '22:30'),
                  ),
                ),
              ],
            ),
          ],
        );
      default:
        const limOptions = ['knee_sensitive', 'lower_back', 'shoulder_sensitive', 'wrist_sensitive'];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Limitations, Routine & Reminders', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: FitTokens.s12),
            const Text('Exercise Limitations (if any)'),
            const SizedBox(height: FitTokens.s8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: limOptions.map((lim) {
                return FilterChip(
                  label: Text(lim.replaceAll('_', ' ')),
                  selected: _limitations.contains(lim),
                  onSelected: (val) => setState(() {
                    if (val) {
                      _limitations.add(lim);
                    } else {
                      _limitations.remove(lim);
                    }
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: FitTokens.s12),
            TextField(
              controller: _injuriesCtrl,
              decoration: const InputDecoration(
                labelText: 'Existing Injuries / Restrictions (optional)',
              ),
            ),
            const SizedBox(height: FitTokens.s16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Add Daily College / Work / Study Block'),
              value: _includeCollegeOrWork,
              onChanged: (v) => setState(() => _includeCollegeOrWork = v),
            ),
            if (_includeCollegeOrWork)
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _routineCategory,
                      decoration: const InputDecoration(labelText: 'Routine'),
                      items: const [
                        DropdownMenuItem(value: 'college', child: Text('College')),
                        DropdownMenuItem(value: 'work', child: Text('Work')),
                        DropdownMenuItem(value: 'study', child: Text('Study')),
                      ],
                      onChanged: (v) => setState(() => _routineCategory = v ?? 'college'),
                    ),
                  ),
                  const SizedBox(width: FitTokens.s8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _routineStart,
                      decoration: const InputDecoration(labelText: 'Start'),
                      items: const ['08:00:00', '09:00:00', '10:00:00']
                          .map((t) => DropdownMenuItem(value: t, child: Text(t.substring(0, 5))))
                          .toList(),
                      onChanged: (v) => setState(() => _routineStart = v ?? '09:00:00'),
                    ),
                  ),
                  const SizedBox(width: FitTokens.s8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _routineEnd,
                      decoration: const InputDecoration(labelText: 'End'),
                      items: const ['15:00:00', '16:00:00', '17:00:00', '18:00:00']
                          .map((t) => DropdownMenuItem(value: t, child: Text(t.substring(0, 5))))
                          .toList(),
                      onChanged: (v) => setState(() => _routineEnd = v ?? '16:00:00'),
                    ),
                  ),
                ],
              ),
            const Divider(height: 24),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Workout Reminders'),
              value: _notifyWorkout,
              onChanged: (v) => setState(() => _notifyWorkout = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Water & Hydration Reminders'),
              value: _notifyWater,
              onChanged: (v) => setState(() => _notifyWater = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Meal Schedule Reminders'),
              value: _notifyMeals,
              onChanged: (v) => setState(() => _notifyMeals = v),
            ),
          ],
        );
    }
  }
}
