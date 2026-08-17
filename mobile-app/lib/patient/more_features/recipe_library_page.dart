import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../config/api.dart';
import '../../services/api_service.dart';
import '../../services/favorites_sync.dart';
import '../../widgets/ios_back_button.dart';
import '../../widgets/custom_dialogs.dart';
import '../../utils/swipeable_page_route.dart';
import 'create_recipe_page.dart';
import 'recipe_detail_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _capitalizeTitle(String? title) {
  if (title == null || title.isEmpty) return '';
  return title
      .split(' ')
      .map(
        (word) => word.isEmpty
            ? ''
            : word[0].toUpperCase() + word.substring(1).toLowerCase(),
      )
      .join(' ');
}

class RecipeLibraryPage extends StatefulWidget {
  final int? patientId;
  final int? nutritionistId;

  const RecipeLibraryPage({super.key, this.patientId, this.nutritionistId});

  @override
  State<RecipeLibraryPage> createState() => _RecipeLibraryPageState();
}

class _RecipeLibraryPageState extends State<RecipeLibraryPage> {
  List<Map<String, dynamic>> _recipes = [];
  final TextEditingController _searchController = TextEditingController();
  Set<String> _favoriteRecipeIds = {};
  bool _isLoading = true;
  String? _errorMessage;
  String _filter =
      'All'; // All, Breakfast, Lunch, Dinner, Snack, Dessert, Drinks
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    if (widget.patientId != null || widget.nutritionistId != null) {
      _loadRecipes();
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload recipes when returning to this page (e.g., after creating a recipe)
    if ((widget.patientId != null || widget.nutritionistId != null) &&
        _recipes.isEmpty &&
        !_isLoading) {
      _loadRecipes();
    }
  }

  Future<void> _loadRecipes() async {
    if (widget.patientId == null && widget.nutritionistId == null) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      // NOTE: Nutritionist recipes are no longer available.
      // Nutritionists now create meal plan templates instead.
      final recipes = widget.nutritionistId != null
          ? <Map<String, dynamic>>[] // Nutritionist recipes removed
          : await ApiService.getPatientRecipes(widget.patientId!);
      if (!mounted) return;
      setState(() {
        _recipes = recipes;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load recipes: ${e.toString()}';
        _isLoading = false;
        // Don't use static recipes - keep empty list to show error
        _recipes = [];
      });
      // Show error to user
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error loading recipes: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _refreshData() async {
    await Future.wait([
      _loadRecipes(),
      _loadFavorites(),
    ]);
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final favIds = prefs.getStringList('favorite_recipes') ?? [];
    setState(() {
      _favoriteRecipeIds = favIds.toSet();
    });
    FavoritesSync.updateRecipeFavorites(_favoriteRecipeIds);
  }

  void _showRecipeOptions(Map<String, dynamic> recipe, String id) {
    final title = recipe['title']?.toString() ?? 'Recipe';
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(title),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(context).pop();
              _editRecipe(recipe, id);
            },
            child: const Text('Edit Recipe'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(context).pop();
              _deleteRecipe(recipe, id);
            },
            child: const Text('Delete Recipe'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  void _editRecipe(Map<String, dynamic> recipe, String id) {
    // Include the id in the recipe data for the edit page
    final recipeWithId = Map<String, dynamic>.from(recipe);
    recipeWithId['id'] = int.tryParse(id) ?? 0;

    if (widget.nutritionistId != null) {
      // NOTE: Nutritionist recipe editing is no longer available.
      // Nutritionists now create meal plan templates instead.
      CustomDialogs.showErrorSnackBar(
        context,
        'Recipe editing is no longer available. Nutritionists now create meal plan templates instead.',
      );
      return;
    } else if (widget.patientId != null) {
      Navigator.of(context)
          .push(
            CupertinoPageRoute(
              builder: (context) => CreateRecipePage(
                patientId: widget.patientId!,
                recipeToEdit: recipeWithId,
              ),
            ),
          )
          .then((result) {
            if (result == true) {
              _loadRecipes();
            }
          });
    }
  }

  Future<void> _deleteRecipe(Map<String, dynamic> recipe, String id) async {
    final title = recipe['title']?.toString() ?? 'Recipe';
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Delete Recipe'),
        content: Text(
          'Are you sure you want to delete "$title"? This action cannot be undone.',
        ),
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

    if (confirmed == true) {
      try {
        if (widget.nutritionistId != null) {
          // NOTE: Nutritionist recipe deletion is no longer available.
          // Nutritionists now create meal plan templates instead.
          throw Exception('Nutritionist recipes are no longer available. Nutritionists now create meal plan templates.');
        } else if (widget.patientId != null) {
          await ApiService.deletePatientRecipe(
            widget.patientId!,
            int.tryParse(id) ?? 0,
          );
        }

        if (!mounted) return;
        CustomDialogs.showSuccessSnackBar(context, 'Recipe deleted');
        _loadRecipes();
      } catch (e) {
        if (!mounted) return;
        CustomDialogs.showErrorSnackBar(context, 'Failed to delete recipe: $e');
      }
    }
  }

  Future<void> _toggleFavorite(String id) async {
    setState(() {
      if (_favoriteRecipeIds.contains(id)) {
        _favoriteRecipeIds.remove(id);
      } else {
        _favoriteRecipeIds.add(id);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_recipes', _favoriteRecipeIds.toList());
    FavoritesSync.updateRecipeFavorites(_favoriteRecipeIds);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Recipe Library',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CupertinoActivityIndicator())
            : _errorMessage != null && _recipes.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        CupertinoIcons.exclamationmark_triangle,
                        size: 64,
                        color: Color(0xFF8E8E93),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: Color(0xFF8E8E93),
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      CupertinoButton(
                        color: CupertinoColors.activeBlue,
                        onPressed: _loadRecipes,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                    child: _buildSearchField(),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: _buildFilterChips(),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _refreshData,
                      child: _filteredRecipes.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 200),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      CupertinoIcons.book_fill,
                                      size: 64,
                                      color: Color(0xFF8E8E93),
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'No recipes yet',
                                      style: TextStyle(
                                        color: Color(0xFF8E8E93),
                                        fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  (widget.patientId != null ||
                                          widget.nutritionistId != null)
                                      ? 'Create your first recipe to get started!'
                                      : 'Sign in to view your recipes',
                                  style: const TextStyle(
                                    color: Color(0xFF8E8E93),
                                    fontSize: 14,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ],
                        )
                        : GridView.builder(
                            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 20,
                                  mainAxisSpacing: 26,
                                  childAspectRatio: 0.75,
                                ),
                            itemCount: _filteredRecipes.length,
                            itemBuilder: (context, index) {
                              final recipe = _filteredRecipes[index];
                              final id = (recipe['id'] ?? '').toString();
                              final isFav =
                                  id.isNotEmpty &&
                                  _favoriteRecipeIds.contains(id);

                              // Map database fields to card format
                              final title = _capitalizeTitle(
                                recipe['title']?.toString() ?? 'Recipe',
                              );
                              final time = recipe['prep_time_minutes'] != null
                                  ? '${recipe['prep_time_minutes']} min'
                                  : recipe['time']?.toString() ?? '';
                              final badge =
                                  recipe['meal_type']?.toString() ??
                                  recipe['badge']?.toString() ??
                                  '';
                              final photoUrl = recipe['photo_url']?.toString();
                              final imageUrl =
                                  photoUrl != null && photoUrl.isNotEmpty
                                  ? (photoUrl.startsWith('http')
                                        ? photoUrl
                                        : '${ApiConfig.baseUrl}/uploads/recipe_images/$photoUrl')
                                  : recipe['image']?.toString() ?? '';

                              return GestureDetector(
                                onTap:
                                    id.isNotEmpty &&
                                        (widget.patientId != null ||
                                            widget.nutritionistId != null)
                                    ? () {
                                        Navigator.of(context)
                                            .push(
                                              SwipeablePageRoute.create(
                                                builder: (_) =>
                                                    RecipeDetailPage(
                                                      patientId:
                                                          widget.patientId,
                                                      nutritionistId:
                                                          widget.nutritionistId,
                                                      recipeId:
                                                          int.tryParse(id) ?? 0,
                                                      mode: RecipeDetailMode
                                                          .library,
                                                    ),
                                              ),
                                            )
                                            .then((deleted) {
                                              // Reload recipes if deleted, otherwise just reload favorites
                                              if (deleted == true) {
                                                _loadRecipes();
                                              }
                                              _loadFavorites();
                                            });
                                      }
                                    : null,
                                onLongPress:
                                    id.isNotEmpty &&
                                        (widget.patientId != null ||
                                            widget.nutritionistId != null)
                                    ? () => _showRecipeOptions(recipe, id)
                                    : null,
                                child: _RecipeCard(
                                  title: title,
                                  time: time,
                                  badge: badge,
                                  imageUrl: imageUrl,
                                  isFavorite: isFav,
                                  onFavoriteToggle: id.isEmpty
                                      ? () {}
                                      : () => _toggleFavorite(id),
                                ),
                              );
                            },
                          ),
                    ),
                    ),
                  ],
                ),
        ),
      floatingActionButton:
          (widget.patientId != null || widget.nutritionistId != null)
          ? Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                width: 60,
                height: 60,
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  borderRadius: BorderRadius.circular(30),
                  color: CupertinoColors.activeBlue,
                  onPressed: () async {
                    // Navigate to create recipe page
                    dynamic result;
                    if (widget.nutritionistId != null) {
                      // NOTE: Nutritionist recipe creation is no longer available.
                      // Nutritionists now create meal plan templates instead.
                      CustomDialogs.showErrorSnackBar(
                        context,
                        'Recipe creation is no longer available. Nutritionists now create meal plan templates instead.',
                      );
                      return;
                    } else {
                      result = await Navigator.of(context).push(
                        SwipeablePageRoute.create(
                          builder: (_) =>
                              CreateRecipePage(patientId: widget.patientId!),
                        ),
                      );
                    }
                    // Reload recipes if a recipe was created
                    if (result == true && mounted) {
                      _loadRecipes();
                    }
                  },
                  child: const Icon(
                    CupertinoIcons.add,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
            )
          : null,
    );
  }

  List<Map<String, dynamic>> get _filteredRecipes {
    Iterable<Map<String, dynamic>> items = _recipes;

    if (_filter != 'All') {
      final target = _filter.toLowerCase();
      items = items.where((r) {
        // Check meal_type for database recipes, badge for static recipes
        final mealType =
            r['meal_type']?.toString() ?? r['badge']?.toString() ?? '';
        return mealType.toLowerCase() == target;
      });
    }

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      items = items.where((r) {
        final title = (r['title'] ?? '').toString().toLowerCase();
        final mealType = (r['meal_type'] ?? r['badge'] ?? '')
            .toString()
            .toLowerCase();
        final subtitle = (r['subtitle'] ?? '').toString().toLowerCase();
        return title.contains(q) ||
            mealType.contains(q) ||
            subtitle.contains(q);
      });
    }

    return items.toList();
  }

  Widget _buildSearchField() {
    return Container(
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
        placeholder: 'Search for recipes...',
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        backgroundColor: Colors.white,
        borderRadius: BorderRadius.circular(16),
        prefixIcon: const Icon(
          CupertinoIcons.search,
          color: Color(0xFF8E8E93),
          size: 20,
        ),
        suffixIcon: Icon(
          CupertinoIcons.xmark_circle_fill,
          color: _searchQuery.isNotEmpty
              ? const Color(0xFFAEAEB2)
              : Colors.transparent,
          size: 18,
        ),
        suffixMode: OverlayVisibilityMode.always,
        onChanged: (value) {
          setState(() => _searchQuery = value.trim());
        },
        onSuffixTap: () {
          if (_searchQuery.isNotEmpty) {
            setState(() {
              _searchQuery = '';
              _searchController.clear();
            });
          }
        },
      ),
    );
  }

  Widget _buildFilterChips() {
    const options = [
      'All',
      'Breakfast',
      'Lunch',
      'Dinner',
      'Snack',
      'Dessert',
      'Drinks',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: options.map((label) => _buildFilterChip(label)).toList(),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    final selected = _filter == label;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GestureDetector(
        onTap: () => setState(() => _filter = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? CupertinoColors.activeBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected
                  ? CupertinoColors.activeBlue
                  : const Color(0xFFE5E5EA),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : const Color(0xFF1C1C1E),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  final String title;
  final String time;
  final String badge;
  final String imageUrl;
  final bool isFavorite;
  final VoidCallback onFavoriteToggle;

  const _RecipeCard({
    required this.title,
    required this.time,
    required this.badge,
    required this.imageUrl,
    required this.isFavorite,
    required this.onFavoriteToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Image + bookmark
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(22),
                  topRight: Radius.circular(22),
                ),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: const Color(0xFFE5E5EA),
                        child: const Center(
                          child: Icon(
                            CupertinoIcons.photo,
                            size: 40,
                            color: Color(0xFF8E8E93),
                          ),
                        ),
                      );
                    },
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: const Color(0xFFE5E5EA),
                        child: const Center(
                          child: CupertinoActivityIndicator(),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                  child: CupertinoButton(
                    padding: const EdgeInsets.all(4),
                    onPressed: onFavoriteToggle,
                    minimumSize: Size(0, 0),
                    child: Icon(
                      isFavorite
                          ? CupertinoIcons.heart_solid
                          : CupertinoIcons.heart,
                      size: 17,
                      color: isFavorite
                          ? CupertinoColors.systemRed
                          : Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF8E8E93),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  time,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFAEAEB2),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
