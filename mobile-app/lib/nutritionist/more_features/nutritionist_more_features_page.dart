import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'nutritionist_nutritional_resources_page.dart';
import '../nutritionist_tasks.dart';
import '../meal_plans/meal_plan_templates_page.dart';
import '../patients/nutritionist_patient_page.dart';
//import '../../widgets/custom_dialogs.dart';
import '../../widgets/ios_back_button.dart';
import '../../utils/swipeable_page_route.dart';

class NutritionistMoreFeaturesPage extends StatelessWidget {
  final int nutritionistId;

  const NutritionistMoreFeaturesPage({super.key, required this.nutritionistId});

  @override
  Widget build(BuildContext context) {
    //const Color iosBlue = CupertinoColors.activeBlue;
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'More Features',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
            decoration: TextDecoration.none,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Title
              Text(
                'Tools & Resources',
                style: textTheme.headlineMedium?.copyWith(
                  decoration: TextDecoration.none,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),

              // Meal Plan Templates Card
              _ActionCard(
                icon: CupertinoIcons.calendar,
                accentColor: const Color(0xFFAF52DE), // iOS purple
                title: 'Meal Plan Templates',
                subtitle: 'Browse and use meal plan templates.',
                onTap: () {
                  Navigator.of(context).push(
                    SwipeablePageRoute.create(
                      builder: (_) =>
                          MealPlanTemplatesPage(nutritionistId: nutritionistId),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // Nutritional Resources Card
              _ActionCard(
                icon: CupertinoIcons.doc_text_fill,
                accentColor: const Color(0xFF34C759), // iOS green
                title: 'Nutritional Resources',
                subtitle: 'Access educational materials and guides.',
                onTap: () {
                  Navigator.of(context).push(
                    SwipeablePageRoute.create(
                      builder: (context) =>
                          NutritionistNutritionalResourcesPage(
                            nutritionistId: nutritionistId,
                          ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // Tasks & Reminders Card
              _ActionCard(
                icon: CupertinoIcons.checkmark_seal_fill,
                accentColor: const Color(0xFFFF3B30), // iOS red
                title: 'Tasks & Reminders',
                subtitle: 'Manage your tasks and set reminders.',
                onTap: () {
                  Navigator.of(context).push(
                    SwipeablePageRoute.create(
                      builder: (context) =>
                          NutritionistTasks(nutritionistId: nutritionistId),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // Patients Card
              _ActionCard(
                icon: CupertinoIcons.person_2_fill,
                accentColor: const Color(0xFF007AFF), // iOS blue
                title: 'Patients',
                subtitle: 'View and manage your patients.',
                onTap: () {
                  Navigator.of(context).push(
                    SwipeablePageRoute.create(
                      builder: (context) => PatientPage(
                        nutritionistId: nutritionistId,
                        initialTab: 'Patients', // Show patients list, not pending
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: accentColor, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleMedium?.copyWith(
                      decoration: TextDecoration.none,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      decoration: TextDecoration.none,
                      color: const Color(0xFF8E8E93),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Icon(
              CupertinoIcons.chevron_right,
              color: Color(0xFFC7C7CC),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
