import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:glucosewise_new/patient/more_features/doctor_records_page.dart';
import 'package:glucosewise_new/patient/more_features/recipe_library_page.dart';
import 'package:glucosewise_new/patient/more_features/food_diary_page.dart';
import 'package:glucosewise_new/patient/more_features/food_log_page.dart';
import 'package:glucosewise_new/patient/more_features/body_measurements_log_page.dart';
import 'package:glucosewise_new/patient/more_features/weight_log_page.dart';
import 'package:glucosewise_new/patient/more_features/glucose_log_page.dart';
import 'package:glucosewise_new/patient/more_features/exercise_log_page.dart';
import 'package:glucosewise_new/patient/more_features/barcode_scanner_page.dart';
import 'package:glucosewise_new/patient/more_features/direct_manual_food_entry_page.dart';
import 'package:glucosewise_new/services/food_search_service.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'create_recipe_page.dart';

class LogPage extends StatefulWidget {
  final VoidCallback? onBackToHome;
  final int? patientId;

  const LogPage({super.key, this.onBackToHome, this.patientId});

  @override
  State<LogPage> createState() => _LogPageState();
}

class _LogPageState extends State<LogPage> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _showSearchResults = false;
  bool _isSearching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) async {
    if (value.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _showSearchResults = false;
        _isSearching = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _showSearchResults = true;
    });

    try {
      final results = await FoodSearchService.searchFoods(value);
      if (mounted) {
        setState(() {
          _searchResults = results;
          _showSearchResults = results.isNotEmpty;
          _isSearching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _searchResults = [];
          _showSearchResults = false;
          _isSearching = false;
        });
      }
    }
  }

  void _clearSearch() {
    setState(() {
      _searchController.clear();
      _searchResults = [];
      _showSearchResults = false;
      _isSearching = false;
    });
  }

  void _onFoodSelected(Map<String, dynamic> food) {
    if (widget.patientId == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please sign in again to log food.',
      );
      return;
    }
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (context) =>
            FoodLogPage(food: food, patientId: widget.patientId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color iosBlue = CupertinoColors.activeBlue;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 0,
      ),
      body: SafeArea(
        top: true,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: MediaQuery.of(context).padding.bottom + 100,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Log & Create',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: CupertinoSearchTextField(
                  controller: _searchController,
                  placeholder: 'Search for food, meals, or brands',
                  backgroundColor: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  prefixIcon: const Icon(
                    CupertinoIcons.search,
                    color: Color(0xFF8E8E93),
                    size: 20,
                  ),
                  suffixIcon: const Icon(
                    CupertinoIcons.xmark_circle_fill,
                    color: Color(0xFFAEAEB2),
                    size: 18,
                  ),
                  style: const TextStyle(fontSize: 16),
                  onChanged: _onSearchChanged,
                  onSuffixTap: _clearSearch,
                ),
              ),
              // Search Results
              if (_showSearchResults) ...[
                const SizedBox(height: 16),
                Container(
                  constraints: const BoxConstraints(maxHeight: 300),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE5E5EA),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 20,
                        spreadRadius: -5,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _searchResults.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: const Color(0xFFE5E5EA),
                    ),
                    itemBuilder: (context, index) {
                      if (_isSearching && index == 0) {
                        return const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(child: CupertinoActivityIndicator()),
                        );
                      }
                      final food = _searchResults[index];
                      final photoUrl = food['photo_url'] as String?;
                      return Container(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          minVerticalPadding: 0,
                          leading: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: iosBlue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: photoUrl != null && photoUrl.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: CachedNetworkImage(
                                      imageUrl: photoUrl,
                                      fit: BoxFit.cover,
                                      width: 48,
                                      height: 48,
                                      placeholder: (context, url) => Container(
                                        color: Colors.grey[200],
                                        child:
                                            const CupertinoActivityIndicator(),
                                      ),
                                      errorWidget: (context, url, error) =>
                                          const Icon(
                                            CupertinoIcons.square_list,
                                            color: CupertinoColors.activeBlue,
                                            size: 24,
                                          ),
                                    ),
                                  )
                                : const Icon(
                                    CupertinoIcons.square_list,
                                    color: CupertinoColors.activeBlue,
                                    size: 24,
                                  ),
                          ),
                          title: Text(
                            food['name'] ?? 'Unknown',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                            ),
                          ),
                          subtitle: Text(
                            food['serving_size'] ?? '1 serving',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF8E8E93),
                            ),
                          ),
                          trailing: const Icon(
                            CupertinoIcons.chevron_right,
                            color: Color(0xFFC7C7CC),
                            size: 18,
                          ),
                          onTap: () => _onFoodSelected(food),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Barcode Scanner Button
              SizedBox(
                height: 52,
                width: double.infinity,
                child: CupertinoButton(
                  color: iosBlue,
                  borderRadius: BorderRadius.circular(26),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  onPressed: () {
                    Navigator.of(context).push(
                      CupertinoPageRoute(
                        builder: (_) =>
                            BarcodeScannerPage(patientId: widget.patientId),
                      ),
                    );
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.max,
                    children: const [
                      Icon(
                        CupertinoIcons.barcode_viewfinder,
                        color: Colors.white,
                        size: 22,
                      ),
                      SizedBox(width: 12),
                      Text(
                        'Scan a Barcode',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Manual Meal Entry Button (NEW)
              SizedBox(
                height: 52,
                width: double.infinity,
                child: CupertinoButton(
                  color: const Color(0xFF34C759), // Green color for manual entry
                  borderRadius: BorderRadius.circular(26),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  onPressed: () {
                    Navigator.of(context).push(
                      CupertinoPageRoute(
                        builder: (_) =>
                            DirectManualFoodEntryPage(patientId: widget.patientId),
                      ),
                    );
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.max,
                    children: const [
                      Icon(
                        CupertinoIcons.pencil_circle_fill,
                        color: Colors.white,
                        size: 22,
                      ),
                      SizedBox(width: 12),
                      Text(
                        'Manual Meal Entry',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 19),

              // Doctor Records Card -
              _ActionCard(
                icon: CupertinoIcons.doc_text_fill,
                accentColor: iosBlue,
                title: 'Doctor Records',
                subtitle: 'Input your latest doctor-checked data',
                onTap: () {
                  if (widget.patientId != null) {
                    Navigator.of(context).push(
                      SwipeablePageRoute.create(
                        builder: (_) =>
                            DoctorRecordsPage(patientId: widget.patientId!),
                      ),
                    );
                  } else {
                    if (mounted) {
                      CustomDialogs.showErrorSnackBar(
                        context,
                        'Unable to load patient information',
                        duration: const Duration(seconds: 3),
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 18),

              // Create a Recipe Card - White background
              _ActionCard(
                icon: CupertinoIcons.book_fill,
                accentColor: iosBlue,
                title: 'Create a Recipe',
                subtitle: 'Combine ingredients to create a new recipe.',
                onTap: () {
                  if (widget.patientId == null) {
                    CustomDialogs.showErrorSnackBar(
                      context,
                      'Please sign in again to create a recipe.',
                    );
                    return;
                  }
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (context) =>
                          CreateRecipePage(patientId: widget.patientId!),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),

              // Recipe Library Card - White background
              _ActionCard(
                icon: CupertinoIcons.collections,
                accentColor: iosBlue,
                title: 'Recipe Library',
                subtitle: 'Browse your saved and suggested recipes.',
                onTap: () {
                  if (widget.patientId == null) {
                    CustomDialogs.showErrorSnackBar(
                      context,
                      'Please sign in again to view recipes.',
                    );
                    return;
                  }
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (_) =>
                          RecipeLibraryPage(patientId: widget.patientId!),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),

              // Food Diary Card - White background
              _ActionCard(
                icon: CupertinoIcons.list_bullet,
                accentColor: iosBlue,
                title: 'Food Diary',
                subtitle: 'Track your daily meals and food intake.',
                onTap: () {
                  if (widget.patientId == null) {
                    CustomDialogs.showErrorSnackBar(
                      context,
                      'Please sign in again to view food diary.',
                    );
                    return;
                  }
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (_) =>
                          FoodDiaryPage(patientId: widget.patientId!),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),

              // Log Weight Card - White background
              _ActionCard(
                icon: CupertinoIcons.scope,
                accentColor: iosBlue,
                title: 'Log Weight',
                subtitle: 'Record your weight for tracking progress.',
                onTap: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (context) =>
                          WeightLogPage(patientId: widget.patientId),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),

              // Log Glucose Card - White background
              _ActionCard(
                icon: CupertinoIcons.drop,
                accentColor: iosBlue,
                title: 'Log Glucose',
                subtitle: 'Track your blood glucose levels.',
                onTap: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (context) =>
                          GlucoseLogPage(patientId: widget.patientId),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),

              // Log Body Measurement Card - White background
              _ActionCard(
                icon: CupertinoIcons.square_list,
                accentColor: iosBlue,
                title: 'Log Body Measurements',
                subtitle: 'Track your body measurements and dimensions.',
                onTap: () {
                  if (widget.patientId == null) {
                    CustomDialogs.showErrorSnackBar(
                      context,
                      'Please sign in again to log measurements.',
                    );
                    return;
                  }
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (_) =>
                          BodyMeasurementsLogPage(patientId: widget.patientId!),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),

              // Log an Exercise Card - White background
              _ActionCard(
                icon: CupertinoIcons.sportscourt,
                accentColor: iosBlue,
                title: 'Log Exercise',
                subtitle: 'Track your workouts and calories burned.',
                onTap: () {
                  if (widget.patientId == null) {
                    CustomDialogs.showErrorSnackBar(
                      context,
                      'Please sign in again to log exercise.',
                    );
                    return;
                  }
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (context) =>
                          ExerciseLogPage(patientId: widget.patientId),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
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
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1C1C1E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF8E8E93),
                    ),
                  ),
                ],
              ),
            ),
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
