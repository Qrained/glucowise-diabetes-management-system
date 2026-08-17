import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../config/api.dart';
import '../../services/api_service.dart';
import '../../services/food_search_service.dart';
import '../../widgets/ios_back_button.dart';
import '../../widgets/dynamic_date_strip.dart';
import '../../widgets/custom_dialogs.dart';
import '../../utils/swipeable_page_route.dart';
import '../../services/food_diary_sync.dart';
import 'recipe_detail_page.dart';
import 'food_log_page.dart';

String _capitalizeTitle(String? title) {
  if (title == null || title.isEmpty) return '';
  return title
      .split(' ')
      .map((word) => word.isEmpty
          ? ''
          : word[0].toUpperCase() + word.substring(1).toLowerCase())
      .join(' ');
}

class FoodDiaryPage extends StatefulWidget {
  final int patientId;
  final Map<String, dynamic>?
  recipeToAdd; // Recipe data when adding from recipe detail

  const FoodDiaryPage({super.key, required this.patientId, this.recipeToAdd});

  @override
  State<FoodDiaryPage> createState() => _FoodDiaryPageState();
}

class _FoodDiaryPageState extends State<FoodDiaryPage> {
  DateTime _selectedDate = DateTime.now();
  String? _selectedMealType; // null means "All"
  List<Map<String, dynamic>> _diaryEntries = [];
  bool _isLoading = true;
  String? _error;

  final List<String> _mealTypes = [
    'Breakfast',
    'Lunch',
    'Dinner',
    'Snack',
    'Dessert',
    'Drinks',
  ];

  @override
  void initState() {
    super.initState();
    _loadDiaryEntries();
    // If recipe is being added, show dialog to select meal type and date
    if (widget.recipeToAdd != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showAddRecipeDialog();
      });
    }
  }

  Future<void> _loadDiaryEntries() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      debugPrint('FoodDiary: Loading entries for patientId=${widget.patientId}, date=${_selectedDate.toIso8601String().split('T')[0]}');
      final entries = await ApiService.getFoodDiaryEntries(
        widget.patientId,
        _selectedDate,
      );
      debugPrint('FoodDiary: Received ${entries.length} entries');
      if (!mounted) return;
      setState(() {
        _diaryEntries = entries;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('FoodDiary: Error loading entries: $e');
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshData() async {
    await _loadDiaryEntries();
  }

  Future<void> _addRecipeToDiary({
    required Map<String, dynamic> recipe,
    required String mealType,
    required DateTime date,
    double servings = 1,
    String? notes,
  }) async {
    try {
      await ApiService.addFoodDiaryEntry(
        patientId: widget.patientId,
        recipeId: recipe['id'],
        mealType: mealType,
        date: date,
        title: recipe['title'] ?? 'Recipe',
        photoUrl: recipe['photo_url'],
        calories: _scaledValue(recipe['calories_kcal'], servings),
        protein: _scaledValue(recipe['protein_g'], servings),
        carbs: _scaledValue(recipe['carbs_g'], servings),
        fat: _scaledValue(recipe['fat_g'], servings),
        servings: servings,
        notes: notes,
      );

      FoodDiarySync.notifyDiaryChanged();

      if (!mounted) return;
      await _loadDiaryEntries();

      CustomDialogs.showSuccessSnackBar(
        context,
        'Recipe added to diary successfully',
      );
    } catch (e) {
      if (!mounted) return;
      CustomDialogs.showErrorSnackBar(context, 'Failed to add recipe: $e');
    }
  }

  int _scaledValue(dynamic value, double servings) {
    final base = value is num
        ? value.toDouble()
        : double.tryParse('$value') ?? 0;
    return (base * servings).round();
  }

  Future<void> _editEntryWithFoodLookup(
    Map<String, dynamic> entry,
    double? diaryServings,
  ) async {
    // Try to find the original food by searching for it by name
    // This will get us the correct serving_size (e.g., "325ml" instead of default "100g")
    String? servingSize;
    Map<String, dynamic>? originalFood;
    
    try {
      // Search for the food by name to get original serving_size
      final foodName = entry['title']?.toString() ?? '';
      if (foodName.isNotEmpty) {
        // Import FoodSearchService at the top of the file
        final searchResults = await FoodSearchService.searchFoods(foodName);
        // Try to find exact match or first result
        if (searchResults.isNotEmpty) {
          // Look for exact name match first
          try {
            originalFood = searchResults.firstWhere(
              (food) => food['name']?.toString().toLowerCase() == foodName.toLowerCase(),
            );
          } catch (_) {
            // No exact match, use first result
            originalFood = searchResults.first;
          }
          servingSize = originalFood['serving_size']?.toString();
        }
      }
    } catch (e) {
      // If lookup fails, we'll use default values
      debugPrint('Could not lookup food: $e');
    }

    // Build food data with correct serving_size if found, otherwise use calculated values
    final foodData = {
      'name': entry['title'],
      'photo_url': entry['photo_url'],
      'serving_size': servingSize ?? '100g', // Use found serving_size or default
      'calories_per_serving': originalFood?['calories_per_serving'] ?? 
          ((entry['calories_kcal'] ?? 0) / (diaryServings ?? 1.0)),
      'carbs_per_serving': originalFood?['carbs_per_serving'] ?? 
          ((entry['carbs_g'] ?? 0) / (diaryServings ?? 1.0)),
      'protein_per_serving': originalFood?['protein_per_serving'] ?? 
          ((entry['protein_g'] ?? 0) / (diaryServings ?? 1.0)),
      'fat_per_serving': originalFood?['fat_per_serving'] ?? 
          ((entry['fat_g'] ?? 0) / (diaryServings ?? 1.0)),
      // Include per-100g values if available from original food
      if (originalFood != null) ...{
        'calories_per_100g': originalFood['calories_per_100g'],
        'carbs_per_100g': originalFood['carbs_per_100g'],
        'protein_per_100g': originalFood['protein_per_100g'],
        'fat_per_100g': originalFood['fat_per_100g'],
      },
    };
    
    if (!mounted) return;
    
    Navigator.of(context)
        .push(
          SwipeablePageRoute.create(
            builder: (_) => FoodLogPage(
              food: foodData,
              patientId: widget.patientId,
              entry: entry,
            ),
          ),
        )
        .then((_) => _loadDiaryEntries());
  }

  void _showAddRecipeDialog() {
    String selectedMealType = widget.recipeToAdd!['meal_type'] ?? 'Breakfast';
    DateTime selectedDate = DateTime.now();
    double selectedServings = 1;
    String notes = '';

    showCupertinoDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return CupertinoAlertDialog(
              title: const Text('Add to Food Diary'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 20),
                  // Date picker
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () async {
                      final picked = await showCupertinoModalPopup<DateTime>(
                        context: context,
                        builder: (_) => Container(
                          height: 300,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(28),
                            ),
                          ),
                          child: CupertinoDatePicker(
                            backgroundColor: Colors.white,
                            initialDateTime: selectedDate,
                            mode: CupertinoDatePickerMode.date,
                            use24hFormat: true,
                            onDateTimeChanged: (DateTime newDate) {
                              setDialogState(() {
                                selectedDate = newDate;
                              });
                            },
                          ),
                        ),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedDate = picked;
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Date:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            DateFormat('MMM dd, yyyy').format(selectedDate),
                            style: const TextStyle(
                              fontSize: 16,
                              color: CupertinoColors.activeBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Meal type picker
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Meal Type',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1C1C1E),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: _mealTypes.map((mealType) {
                            final selected = selectedMealType == mealType;
                            return GestureDetector(
                              onTap: () {
                                setDialogState(() {
                                  selectedMealType = mealType;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? CupertinoColors.activeBlue
                                      : const Color(0xFFF5F5F7),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? CupertinoColors.activeBlue
                                        : const Color(0xFFE5E5EA),
                                  ),
                                  boxShadow: selected
                                      ? [
                                          BoxShadow(
                                            color: CupertinoColors.activeBlue
                                                .withValues(alpha: 0.25),
                                            blurRadius: 12,
                                            offset: const Offset(0, 6),
                                          ),
                                        ]
                                      : [],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: Text(
                                    mealType,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: selected
                                          ? Colors.white
                                          : const Color(0xFF1C1C1E),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Servings selector
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Servings eaten',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              setDialogState(() {
                                selectedServings = (selectedServings - 0.5)
                                    .clamp(0.5, 20);
                              });
                            },
                            child: const Icon(
                              CupertinoIcons.minus_circle,
                              color: CupertinoColors.activeBlue,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              selectedServings
                                  .toStringAsFixed(
                                    selectedServings % 1 == 0 ? 0 : 1,
                                  )
                                  .replaceFirst(RegExp(r'\.0$'), ''),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              setDialogState(() {
                                selectedServings = (selectedServings + 0.5)
                                    .clamp(0.5, 20);
                              });
                            },
                            child: const Icon(
                              CupertinoIcons.add_circled,
                              color: CupertinoColors.activeBlue,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Notes input
                  CupertinoTextField(
                    placeholder: 'Notes (optional)',
                    onChanged: (value) => notes = value,
                    minLines: 2,
                    maxLines: 3,
                  ),
                ],
              ),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                CupertinoDialogAction(
                  isDefaultAction: true,
                  onPressed: () {
                    Navigator.of(context).pop();
                    _addRecipeToDiary(
                      recipe: widget.recipeToAdd!,
                      mealType: selectedMealType,
                      date: selectedDate,
                      servings: selectedServings,
                      notes: notes.trim().isEmpty ? null : notes.trim(),
                    );
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Map<String, List<Map<String, dynamic>>> _groupEntriesByMealType() {
    final grouped = <String, List<Map<String, dynamic>>>{};

    for (var entry in _diaryEntries) {
      final mealType = entry['meal_type'] ?? 'Other';
      if (_selectedMealType != null && mealType != _selectedMealType) {
        continue;
      }
      if (!grouped.containsKey(mealType)) {
        grouped[mealType] = [];
      }
      grouped[mealType]!.add(entry);
    }

    // Sort meal types in order
    final sorted = <String, List<Map<String, dynamic>>>{};
    for (var mealType in _mealTypes) {
      if (grouped.containsKey(mealType)) {
        sorted[mealType] = grouped[mealType]!;
      }
    }
    // Add any other meal types
    for (var key in grouped.keys) {
      if (!sorted.containsKey(key)) {
        sorted[key] = grouped[key]!;
      }
    }

    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final groupedEntries = _groupEntriesByMealType();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        centerTitle: true,
        title: const Text(
          'Food Diary',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
          ),
        ),
      ),
      body: Column(
        children: [
          // Date and Meal Type Filters
          const SizedBox(height: 20),
          DynamicDateStrip(
            primaryColor: CupertinoColors.activeBlue,
            initialDate: _selectedDate,
            onDateChanged: (date) async {
              setState(() => _selectedDate = date);
              await _loadDiaryEntries();
            },
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildSegmentChip('All', null),
                          ..._mealTypes.map(
                            (type) => _buildSegmentChip(type, type),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      width: 32,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [Colors.white.withValues(alpha: 0.0), Colors.white],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Entries List
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshData,
              child: _isLoading
                  ? ListView(children: [const Center(child: CupertinoActivityIndicator())])
                  : _error != null
                  ? ListView(
                      children: [
                        SizedBox(height: MediaQuery.of(context).size.height * 0.3),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Error loading entries',
                              style: TextStyle(color: Colors.red[700]),
                            ),
                            const SizedBox(height: 12),
                            CupertinoButton(
                              onPressed: _loadDiaryEntries,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ],
                    )
                  : groupedEntries.isEmpty
                  ? ListView(
                      children: [
                        SizedBox(height: MediaQuery.of(context).size.height * 0.3),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              CupertinoIcons.book,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'No entries for this date',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: groupedEntries.length,
                    itemBuilder: (context, index) {
                      final mealType = groupedEntries.keys.elementAt(index);
                      final entries = groupedEntries[mealType]!;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Meal type header
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              mealType,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1C1C1E),
                              ),
                            ),
                          ),
                          // Entries for this meal type
                          ...entries.map((entry) => _buildEntryCard(entry)),
                          if (index < groupedEntries.length - 1)
                            const SizedBox(height: 24),
                        ],
                      );
                    },
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentChip(String label, String? mealType) {
    final isSelected =
        _selectedMealType == mealType ||
        (mealType == null && _selectedMealType == null);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedMealType = mealType;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? CupertinoColors.activeBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : Colors.black,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntryCard(Map<String, dynamic> entry) {
    final title = _capitalizeTitle(entry['title']?.toString() ?? 'Food Entry');
    final calories = entry['calories_kcal'] ?? 0;
    final protein = entry['protein_g'] ?? 0;
    final carbs = entry['carbs_g'] ?? 0;
    final fat = entry['fat_g'] ?? 0;
    final entryId = entry['id'];
    final servingsValue = entry['servings'];
    final double? diaryServings = servingsValue is num
        ? servingsValue.toDouble()
        : double.tryParse(servingsValue?.toString() ?? '');
    final imageUrl = _getImageUrl(entry['photo_url']);
    final recipeId = entry['recipe_id'];
    final canOpenRecipe = recipeId is int && recipeId > 0;

    return Dismissible(
      key: ValueKey('diary_entry_${entry['id']}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _deleteEntry(entry['id']),
      background: Container(
        margin: const EdgeInsets.only(bottom: 18),
        decoration: BoxDecoration(
          color: CupertinoColors.destructiveRed.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(24),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: const Icon(
          CupertinoIcons.delete_solid,
          color: CupertinoColors.destructiveRed,
        ),
      ),
      child: GestureDetector(
        onTap: () {
          if (canOpenRecipe) {
            // Open recipe detail page
            Navigator.of(context)
                .push(
                  SwipeablePageRoute.create(
                    builder: (_) => RecipeDetailPage(
                      patientId: widget.patientId,
                      recipeId: recipeId,
                      mode: RecipeDetailMode.tracking,
                      diaryEntryId: entryId is int ? entryId : null,
                      diaryServings: diaryServings,
                    ),
                  ),
                )
                .then((_) => _loadDiaryEntries());
          } else {
            // Edit entry - open FoodLogPage in edit mode
            // Try to fetch original food data to get accurate serving_size
            _editEntryWithFoodLookup(entry, diaryServings);
          }
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 18),
          padding: const EdgeInsets.all(0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      height: 160,
                      color: const Color(0xFFE5E5EA),
                      child: const Center(child: CupertinoActivityIndicator()),
                    ),
                    errorWidget: (context, url, error) => Container(
                      height: 160,
                      color: const Color(0xFFE5E5EA),
                      child: const Center(
                        child: Icon(
                          CupertinoIcons.photo,
                          color: Color(0xFF8E8E93),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1C1C1E),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$calories kcal • ${protein}g Protein • ${carbs}g Carbs • ${fat}g Fat',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF8E8E93),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (canOpenRecipe)
                          const Icon(
                            CupertinoIcons.chevron_right,
                            color: Color(0xFFAEAEB2),
                            size: 18,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getImageUrl(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) {
      return '';
    }
    if (photoUrl.startsWith('http://') || photoUrl.startsWith('https://')) {
      return photoUrl;
    }
    return '${ApiConfig.baseUrl}/uploads/recipe_images/$photoUrl';
  }

  Future<bool> _deleteEntry(int entryId) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Delete Entry'),
        content: const Text('Are you sure you want to delete this entry?'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return false;
    }

    try {
      await ApiService.deleteFoodDiaryEntry(widget.patientId, entryId);
      if (!mounted) return true;
      FoodDiarySync.notifyDiaryChanged();
      await _loadDiaryEntries();
      CustomDialogs.showSuccessSnackBar(context, 'Entry deleted successfully');
      return true;
    } catch (e) {
      if (!mounted) return false;
      CustomDialogs.showErrorSnackBar(context, 'Failed to delete entry: $e');
      return false;
    }
  }
}
