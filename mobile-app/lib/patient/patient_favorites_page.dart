import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/favorites_sync.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/patient/more_features/recipe_detail_page.dart';

enum FavoritesFilter { all, recipes, articles, videos }

class PatientFavoritesPage extends StatefulWidget {
  final int? patientId;

  const PatientFavoritesPage({super.key, this.patientId});

  @override
  State<PatientFavoritesPage> createState() => _PatientFavoritesPageState();
}

class _PatientFavoritesPageState extends State<PatientFavoritesPage> {
  FavoritesFilter _filter = FavoritesFilter.all;
  Set<String> _favoriteArticles = {};
  Set<String> _favoriteVideos = {};
  Set<String> _favoriteRecipes = {};
  List<Map<String, dynamic>> _allRecipes = []; // Store all loaded recipes
  bool _isLoadingRecipes = false;
  String _recipeMealFilter =
      'All'; // All, Breakfast, Lunch, Dinner, Snack, Dessert

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _loadRecipes();
  }

  Future<void> _loadRecipes() async {
    if (widget.patientId == null) return;
    
    setState(() {
      _isLoadingRecipes = true;
    });

    try {
      final recipes = await ApiService.getPatientRecipes(widget.patientId!);
      if (mounted) {
        setState(() {
          _allRecipes = recipes;
          _isLoadingRecipes = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading recipes: $e');
      if (mounted) {
        setState(() {
          _isLoadingRecipes = false;
        });
      }
    }
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _favoriteArticles = (prefs.getStringList('favorite_articles') ?? [])
          .toSet();
      _favoriteVideos = (prefs.getStringList('favorite_videos') ?? []).toSet();
      _favoriteRecipes = (prefs.getStringList('favorite_recipes') ?? [])
          .toSet();
    });
    FavoritesSync.updateArticleFavorites(_favoriteArticles);
    FavoritesSync.updateVideoFavorites(_favoriteVideos);
    FavoritesSync.updateRecipeFavorites(_favoriteRecipes);
  }

  Future<void> _refreshData() async {
    await Future.wait([
      _loadFavorites(),
      _loadRecipes(),
    ]);
  }

  Future<void> _toggleArticle(String title) async {
    setState(() {
      if (_favoriteArticles.contains(title)) {
        _favoriteArticles.remove(title);
      } else {
        _favoriteArticles.add(title);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_articles', _favoriteArticles.toList());
    FavoritesSync.updateArticleFavorites(_favoriteArticles);
  }

  Future<void> _toggleVideo(String title) async {
    setState(() {
      if (_favoriteVideos.contains(title)) {
        _favoriteVideos.remove(title);
      } else {
        _favoriteVideos.add(title);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_videos', _favoriteVideos.toList());
    FavoritesSync.updateVideoFavorites(_favoriteVideos);
  }

  Future<void> _toggleRecipe(String id) async {
    setState(() {
      if (_favoriteRecipes.contains(id)) {
        _favoriteRecipes.remove(id);
      } else {
        _favoriteRecipes.add(id);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_recipes', _favoriteRecipes.toList());
    FavoritesSync.updateRecipeFavorites(_favoriteRecipes);
  }

  String _getRecipeImageUrl(dynamic photoUrl) {
    if (photoUrl == null || photoUrl.toString().isEmpty) {
      return '';
    }
    final url = photoUrl.toString();
    if (url.startsWith('http')) {
      return url;
    }
    return '${ApiConfig.baseUrl}/uploads/recipe_images/$url';
  }

  Widget _buildRecipeFilterChips() {
    const options = ['All', 'Breakfast', 'Lunch', 'Dinner', 'Snack', 'Dessert', 'Drinks', 'Other'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7FA),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.9),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: options.map((label) {
            final bool selected = _recipeMealFilter == label;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () {
                  setState(() => _recipeMealFilter = label);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? CupertinoColors.activeBlue : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: selected
                          ? CupertinoColors.activeBlue
                          : const Color(0xFFD1D1D6),
                      width: 0.9,
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: CupertinoColors.activeBlue.withValues(
                                alpha: 0.16,
                              ),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? Colors.white : const Color(0xFF1C1C1E),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // Catalogs to map titles to metadata
  List<Map<String, String>> get _articleCatalog => [
    {
      'title': 'Stay Hydrated',
      'subtitle': 'Drink water regularly to support digestion and blood sugar.',
      'image':
          'https://empoweringhealthoptions.com/wp-content/uploads/2024/08/Benefits-of-staying-hydrated.jpg',
      'description':
          'Staying hydrated is essential for overall health, especially for people managing diabetes. Drinking water before meals can help you feel fuller, which may prevent overeating and help maintain stable blood sugar levels. Water also aids in digestion and helps your body process nutrients more effectively. Aim to drink at least 8 glasses of water per day, and remember that water is the best choice for hydration without adding calories or affecting blood sugar.',
    },
    {
      'title': 'Mindful Eating',
      'subtitle': 'Slow down, enjoy each bite, and listen to your hunger cues.',
      'image':
          'https://images.onlymyhealth.com/imported/images/2023/August/26_Aug_2023/Main-mindful-eating.jpg',
      'description':
          'Mindful eating involves paying full attention to your eating experience, from the taste and texture of food to your body\'s hunger and fullness cues. When you eat slowly and consciously, you give your brain time to register that you\'re full, which can help prevent overeating. This practice can be particularly beneficial for diabetes management, as it helps you make better food choices and maintain portion control. Try to eat without distractions, chew your food thoroughly, and savor each bite.',
    },
    {
      'title': 'Balanced Breakfast',
      'subtitle': 'Start your day with protein and fibre for steady energy.',
      'image':
          'https://images.unsplash.com/photo-1533089860892-a7c6f0a88666?w=800',
      'description':
          'A balanced breakfast that includes protein and fiber is crucial for starting your day on the right foot, especially for diabetes management. Protein helps you feel full longer and has minimal impact on blood sugar, while fiber slows down the absorption of carbohydrates, preventing blood sugar spikes. Good breakfast options include eggs with whole-grain toast, Greek yogurt with berries, or oatmeal with nuts and seeds. This combination helps maintain steady blood sugar levels throughout the morning and prevents mid-morning cravings.',
    },
    {
      'title': 'Regular Exercise',
      'subtitle': 'Move your body daily to improve insulin sensitivity.',
      'image':
          'https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?w=800',
      'description':
          'Regular physical activity is one of the most important factors in diabetes management. Exercise helps your muscles use glucose more effectively, which can lower blood sugar levels and improve insulin sensitivity. Aim for at least 30 minutes of moderate-intensity exercise most days of the week. This can include activities like brisk walking, swimming, cycling, or dancing. Exercise also helps with weight management, reduces stress, and improves overall cardiovascular health. Always consult with your healthcare provider before starting a new exercise routine.',
    },
    {
      'title': 'Understanding HbA1c',
      'subtitle': 'Learn how to read and understand your HbA1c results.',
      'image':
          'https://www.fitterfly.com/blog/wp-content/uploads/2022/04/HbA1c-Test-Chart-Hemoglobin-A1c.webp',
      'description':
          'HbA1c (Hemoglobin A1c) is a crucial blood test that shows your average blood glucose levels over the past 2-3 months. It measures how much glucose has attached to your red blood cells. Understanding your HbA1c results is essential for diabetes management.\n\nHow to Read HbA1c Results:\n• Normal: Below 5.7% (below 39 mmol/mol)\n• Prediabetes: 5.7% to 6.4% (39-47 mmol/mol)\n• Diabetes: 6.5% or higher (48 mmol/mol or higher)\n\nFor people with diabetes, the target is typically:\n• Well-controlled: Below 7.0% (below 53 mmol/mol)\n• Needs improvement: 7.0% to 8.0% (53-64 mmol/mol)\n• Poorly controlled: Above 8.0% (above 64 mmol/mol)\n\nYour doctor will help you set a personalized target based on your age, health conditions, and diabetes type. Lower HbA1c reduces the risk of diabetes complications like heart disease, kidney problems, and nerve damage. Regular monitoring every 3-6 months helps track your progress and adjust treatment as needed.',
    },
    {
      'title': 'Protein in Urine (Proteinuria)',
      'subtitle':
          'Why protein in urine matters and how to protect your kidneys.',
      'image': 'https://i.ytimg.com/vi/BnWEYLJVc4Q/hqdefault.jpg',
      'description':
          'Proteinuria, or protein in urine, occurs when your kidneys allow protein to leak into your urine instead of keeping it in your blood. This is a serious concern, especially for people with diabetes, as it can indicate kidney damage (diabetic nephropathy).\n\nWhat Happens When You Have Protein in Urine:\n• Early stage: Small amounts of protein (microalbuminuria) may not cause symptoms but indicate kidney stress\n• Progressive stage: As kidney function declines, more protein leaks out\n• Advanced stage: Can lead to kidney disease, swelling (edema), high blood pressure, and eventually kidney failure\n\nRisk Factors:\n• Poorly controlled diabetes\n• High blood pressure\n• Long duration of diabetes\n• Family history of kidney disease\n\nPrevention and Management:\n• Keep blood sugar well-controlled (HbA1c below 7%)\n• Manage blood pressure (target: below 130/80 mmHg)\n• Take prescribed medications (ACE inhibitors or ARBs)\n• Regular urine tests to monitor protein levels\n• Maintain a healthy diet low in sodium and protein\n• Avoid smoking and limit alcohol\n\nEarly detection through regular urine tests allows for timely treatment to slow or prevent kidney damage. If you notice foamy urine or swelling, consult your doctor immediately.',
    },
    {
      'title': 'Fasting During Ramadan',
      'subtitle': 'Tips to fast safely with diabetes during Ramadan.',
      'image':
          'https://diahome.com/wp-content/uploads/2021/04/ramadan-diabetes.jpg',
      'description':
          'Fasting during Ramadan can be challenging for people with diabetes, but with proper planning and medical guidance, it can be done safely. The key is to balance religious observance with diabetes management.\n\nBefore Fasting:\n• Consult your doctor or diabetes care team at least 1-2 months before Ramadan\n• Discuss medication adjustments (timing and dosages may need changes)\n• Get a comprehensive health check-up\n• Learn to recognize signs of dangerously low or high blood sugar\n\nDuring Fasting:\n• Monitor blood glucose levels regularly (this does not break the fast)\n• Break your fast immediately if blood sugar drops below 70 mg/dL (3.9 mmol/L) or rises above 300 mg/dL (16.7 mmol/L)\n• Stay hydrated during non-fasting hours (drink plenty of water)\n• Eat balanced meals at Suhoor (pre-dawn meal) and Iftar (evening meal)\n• Include complex carbohydrates, protein, and healthy fats\n• Avoid sugary and fried foods\n• Get adequate sleep\n\nSuhoor (Pre-Dawn Meal) Tips:\n• Eat slowly digesting foods (whole grains, oats, beans)\n• Include protein (eggs, yogurt, nuts)\n• Drink plenty of water\n• Avoid simple sugars\n\nIftar (Evening Meal) Tips:\n• Break fast with dates and water (in moderation)\n• Start with a balanced meal including vegetables, lean protein, and whole grains\n• Avoid overeating\n• Stay active with light exercise after Iftar\n\nWho Should Not Fast:\n• People with poorly controlled diabetes\n• Those with severe complications (kidney disease, heart problems)\n• Pregnant women with diabetes\n• Elderly with multiple health conditions\n• Those who have had recent episodes of severe hypoglycemia or diabetic ketoacidosis\n\nRemember: Your health comes first. If fasting poses serious risks, religious exemptions may apply. Always prioritize your wellbeing and work closely with your healthcare team.',
    },
  ];

  List<Map<String, dynamic>> get _videoCatalog => [
    {
      'title': 'Healthy Eating Tips',
      'subtitle': 'Portion tips for balanced, diabetes-friendly meals.',
      'thumbnail':
          'https://www.verywellfit.com/thmb/DmfPZY2OPUSn3TfhCq8uB0Lw9y0=/1500x0/filters:no_upscale():max_bytes(150000):strip_icc()/VWFit-Meal-Plan-Journey-1-Week-Healthy-and-Balance-Meal-Plan-6ee43578918947a4b687922d614f2be3.jpg',
      'source': const _VideoSource.asset('assets/videos/healthy_eating.mp4'),
    },
    {
      'title': 'Types of Diabetes',
      'subtitle': 'Understand the differences between diabetes types.',
      'thumbnail':
          'https://uploads-ssl.webflow.com/61a0875915332c1fd8109f03/63035a8cccff5c5246811939_difference-between-type-1-and-type-2-diabetes.jpg',
      'source': const _VideoSource.asset('assets/videos/types_of_diabetes.mp4'),
    },
    {
      'title': 'Why do you get diabetes?',
      'subtitle': 'Simple explanation of risk factors for diabetes.',
      'thumbnail':
          'https://www.creativefabrica.com/wp-content/uploads/2020/12/30/Portrait-people-thinking-problem-solving-Graphics-6929766-1.jpg',
      'source': const _VideoSource.asset(
        'assets/videos/why_do_you_get_diabetes.mp4',
      ),
    },
    {
      'title': '36-Hour Fasting Journey',
      'subtitle': 'Follow a fasting journey and learn key safety reminders.',
      'thumbnail': 'https://i.ytimg.com/vi/URSwRHb4Uv0/maxresdefault.jpg',
      'source': const _VideoSource.asset('assets/videos/36_hours_fasting.mp4'),
    },
    {
      'title': 'Panduan Mengurangkan Gula untuk Kesihatan',
      'subtitle': 'Langkah mudah untuk membantu pesakit diabetes mengawal pengambilan gula, mengurus paras glukosa darah, dan meningkatkan kesedaran kesihatan harian.',
      'thumbnail': 'https://vitameal.co.id/wp-content/uploads/2024/07/08-Infografis-Vitameal-Buah-untuk-penderita-diabetes-1024x762.png',
      'source': const _VideoSource.asset('assets/videos/cutting_sugar_tips.mp4'),
    },
  ];

  @override
  Widget build(BuildContext context) {
    final favoriteArticleItems = _articleCatalog
        .where((a) => _favoriteArticles.contains(a['title']))
        .toList();
    final favoriteVideoItems = _videoCatalog
        .where((v) => _favoriteVideos.contains(v['title']))
        .toList();
    
    // Use real recipes instead of hardcoded catalog
    var favoriteRecipeItems = _allRecipes
        .where((r) => _favoriteRecipes.contains(r['id']?.toString() ?? ''))
        .toList();

    if (_recipeMealFilter != 'All') {
      if (_recipeMealFilter == 'Other') {
        // Show recipes without a meal_type
        favoriteRecipeItems = favoriteRecipeItems
            .where((r) {
              final mealType = (r['meal_type'] ?? '').toString().trim();
              return mealType.isEmpty;
            })
            .toList();
      } else {
        final target = _recipeMealFilter.toLowerCase();
        favoriteRecipeItems = favoriteRecipeItems
            .where((r) {
              final mealType = (r['meal_type'] ?? '').toString().toLowerCase();
              return mealType == target || mealType.contains(target);
            })
            .toList();
      }
    }

    const Color background = Color(0xFFF2F2F7); // iOS system background

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Favorites',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(80),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [const SizedBox(height: 8), _buildSegmentedControl()],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: RefreshIndicator(
            onRefresh: _refreshData,
            child: ListView(
              key: ValueKey(_filter),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: [
              if (_filter == FavoritesFilter.all ||
                      _filter == FavoritesFilter.recipes) ...[
                const _SectionHeader(
                  label: 'Recipes',
                  accentColor: Color(0xFFFF9F43),
                ),
                const SizedBox(height: 14),
                _buildRecipeFilterChips(),
                const SizedBox(height: 20),
                if (_isLoadingRecipes)
                  const Center(child: CupertinoActivityIndicator())
                else if (favoriteRecipeItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Center(
                      child: Text(
                        'No favorite recipes found for this filter.',
                        style: TextStyle(
                          color: Color(0xFF8A8F98),
                          fontSize: 15,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  )
                else
                  ...favoriteRecipeItems.map(
                    (r) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _FavoriteRecipeCard(
                        title: r['title'] ?? '',
                        badge: r['meal_type'] ?? '',
                        time: '${r['prep_time_minutes'] ?? 0} min',
                        imageUrl: _getRecipeImageUrl(r['photo_url']),
                        isFavorite: _favoriteRecipes.contains(r['id']?.toString() ?? ''),
                        onFavoriteToggle: () {
                          final id = r['id']?.toString();
                          if (id != null) _toggleRecipe(id);
                        },
                        onTap: () {
                          // Navigate to recipe detail page
                          final recipeId = r['id'];
                          if (recipeId != null) {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => RecipeDetailPage(
                                  recipeId: recipeId is int ? recipeId : int.tryParse(recipeId.toString()) ?? 0,
                                  patientId: widget.patientId,
                                ),
                              ),
                            ).then((_) {
                              // Refresh favorites when coming back
                              _loadFavorites();
                            });
                          }
                        },
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
              ],
              if ((_filter == FavoritesFilter.all ||
                      _filter == FavoritesFilter.articles) &&
                  favoriteArticleItems.isNotEmpty) ...[
                const _SectionHeader(
                  label: 'Articles',
                  accentColor: CupertinoColors.activeBlue,
                ),
                const SizedBox(height: 14),
                ...favoriteArticleItems.map(
                  (a) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _FavoriteArticleCard(
                      title: a['title']!,
                      subtitle: a['subtitle']!,
                      imageUrl: a['image']!,
                      onTap: () => _showArticleDetailDialog(
                        title: a['title']!,
                        description: a['description'] ?? '',
                        imageUrl: a['image']!,
                      ),
                      onFavoriteToggle: () => _toggleArticle(a['title']!),
                      isFavorite: _favoriteArticles.contains(a['title']),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              if ((_filter == FavoritesFilter.all ||
                      _filter == FavoritesFilter.videos) &&
                  favoriteVideoItems.isNotEmpty) ...[
                const _SectionHeader(
                  label: 'Video Tips',
                  accentColor: Color(0xFFE74C3C),
                ),
                const SizedBox(height: 14),
                ...favoriteVideoItems.map(
                  (v) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _FavoriteVideoCard(
                      title: v['title'] as String,
                      description: v['subtitle'] as String,
                      thumbnail: v['thumbnail'] as String,
                      source: v['source'] as _VideoSource,
                      onTap: () =>
                          _showVideoDialog(source: v['source'] as _VideoSource),
                      onFavoriteToggle: () => _toggleVideo(v['title']!),
                      isFavorite: _favoriteVideos.contains(v['title']),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              if ((_filter == FavoritesFilter.recipes &&
                      favoriteRecipeItems.isEmpty) ||
                  (_filter == FavoritesFilter.articles &&
                      favoriteArticleItems.isEmpty) ||
                  (_filter == FavoritesFilter.videos &&
                      favoriteVideoItems.isEmpty))
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Center(
                    child: Text(
                      'No favorites yet in this category.',
                      style: TextStyle(
                        color: const Color(0xFF8A8F98),
                        fontSize: 15,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  void _showArticleDetailDialog({
    required String title,
    required String description,
    required String imageUrl,
  }) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxDialogHeight = screenHeight * 0.85;

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxDialogHeight),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    child: Stack(
                      children: [
                        GestureDetector(
                          onTap: () => _showFullImageDialog(imageUrl),
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: CachedNetworkImage(
                              imageUrl: imageUrl,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              progressIndicatorBuilder:
                                  (context, url, downloadProgress) {
                                    return Container(
                                      color: Colors.grey[200],
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          value: downloadProgress.progress,
                                        ),
                                      ),
                                    );
                                  },
                              errorWidget: (context, url, error) {
                                return Container(
                                  color: Colors.grey[200],
                                  child: const Icon(
                                    Icons.broken_image,
                                    size: 50,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        Positioned(
                          top: 12,
                          right: 12,
                          child: GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildFormattedDescription(description),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFormattedDescription(String description) {
    final List<TextSpan> spans = [];
    final lines = description.split('\n');

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trim().isEmpty) {
        spans.add(const TextSpan(text: '\n'));
        continue;
      }

      if (line.trim().endsWith(':') &&
          line.length < 50 &&
          !line.startsWith('•')) {
        spans.add(
          TextSpan(
            text: '$line\n',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2196F3),
              height: 1.6,
            ),
          ),
        );
        continue;
      }

      if (line.trim().startsWith('•')) {
        final parts = line.split(':');
        if (parts.length > 1) {
          spans.addAll([
            TextSpan(
              text: '• ',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
            TextSpan(
              text: '${parts[0].substring(1).trim()}: ',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF4CAF50),
                height: 1.6,
              ),
            ),
            TextSpan(
              text: '${parts.sublist(1).join(':')}\n',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
          ]);
        } else {
          spans.add(
            TextSpan(
              text: '$line\n',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
          );
        }
        continue;
      }

      final text = line;
      final warningPhrases = [
        r'kidney failure',
        r'kidney disease',
        r'severe complications',
        r'serious concern',
        r'dangerously low',
        r'dangerously high',
        r'break your fast immediately',
        r'consult your doctor immediately',
        r'religious exemptions',
        r'health comes first',
      ];

      final importantPhrases = [
        r'early detection',
        r'regular monitoring',
        r'comprehensive health check',
        r'medication adjustments',
        r'personalized target',
        r'blood sugar well-controlled',
        r'manage blood pressure',
      ];

      int lastMatchEnd = 0;
      final matches =
          <
            ({
              int start,
              int end,
              String text,
              Color color,
              FontWeight? weight,
              bool isWarning,
            })
          >[];

      for (final phrase in warningPhrases) {
        final regex = RegExp(phrase, caseSensitive: false);
        for (final match in regex.allMatches(text)) {
          matches.add((
            start: match.start,
            end: match.end,
            text: match.group(0)!,
            color: Colors.red,
            weight: FontWeight.bold,
            isWarning: true,
          ));
        }
      }

      for (final phrase in importantPhrases) {
        final regex = RegExp(phrase, caseSensitive: false);
        for (final match in regex.allMatches(text)) {
          if (!matches.any(
            (m) => m.start <= match.start && m.end >= match.end,
          )) {
            matches.add((
              start: match.start,
              end: match.end,
              text: match.group(0)!,
              color: const Color(0xFFFF9800),
              weight: FontWeight.bold,
              isWarning: false,
            ));
          }
        }
      }

      final numberRegex = RegExp(
        r'\d+\.?\d*\s*(%|mg/dL|mmol/mol|mmHg)',
        caseSensitive: false,
      );
      for (final match in numberRegex.allMatches(text)) {
        if (!matches.any((m) => m.start <= match.start && m.end >= match.end)) {
          matches.add((
            start: match.start,
            end: match.end,
            text: match.group(0)!,
            color: const Color(0xFF2196F3),
            weight: FontWeight.bold,
            isWarning: false,
          ));
        }
      }

      final wordRegex = RegExp(
        r'\b(serious|severe|dangerously|immediately|failure|consult|important|target|below|above|critical|urgent)\b',
        caseSensitive: false,
      );
      for (final match in wordRegex.allMatches(text)) {
        if (!matches.any((m) => m.start <= match.start && m.end >= match.end)) {
          final word = match.group(0)!.toLowerCase();
          final isWarning =
              word.contains('serious') ||
              word.contains('severe') ||
              word.contains('dangerously') ||
              word.contains('failure') ||
              word.contains('immediately') ||
              word.contains('critical') ||
              word.contains('urgent');

          matches.add((
            start: match.start,
            end: match.end,
            text: match.group(0)!,
            color: isWarning ? Colors.red : const Color(0xFFFF9800),
            weight: FontWeight.bold,
            isWarning: isWarning,
          ));
        }
      }

      matches.sort((a, b) => a.start.compareTo(b.start));
      final filteredMatches =
          <
            ({
              int start,
              int end,
              String text,
              Color color,
              FontWeight? weight,
              bool isWarning,
            })
          >[];

      for (final match in matches) {
        if (filteredMatches.isEmpty ||
            match.start >= filteredMatches.last.end) {
          filteredMatches.add(match);
        } else if (match.isWarning && !filteredMatches.last.isWarning) {
          filteredMatches.removeLast();
          filteredMatches.add(match);
        }
      }

      for (final match in filteredMatches) {
        if (match.start > lastMatchEnd) {
          spans.add(
            TextSpan(
              text: text.substring(lastMatchEnd, match.start),
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
          );
        }

        spans.add(
          TextSpan(
            text: match.text,
            style: TextStyle(
              fontSize: 15,
              color: match.color,
              fontWeight: match.weight,
              backgroundColor: match.isWarning
                  ? Colors.red.withValues(alpha: 0.15)
                  : match.color == const Color(0xFFFF9800)
                  ? const Color(0xFFFF9800).withValues(alpha: 0.1)
                  : null,
              height: 1.6,
            ),
          ),
        );

        lastMatchEnd = match.end;
      }

      if (lastMatchEnd < text.length) {
        spans.add(
          TextSpan(
            text: text.substring(lastMatchEnd),
            style: TextStyle(
              fontSize: 15,
              color: Colors.grey[700],
              height: 1.6,
            ),
          ),
        );
      }

      if (i < lines.length - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return RichText(
      textAlign: TextAlign.justify,
      text: TextSpan(children: spans),
    );
  }

  void _showFullImageDialog(String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    progressIndicatorBuilder: (context, url, downloadProgress) {
                      return Container(
                        color: Colors.black,
                        child: Center(
                          child: CircularProgressIndicator(
                            value: downloadProgress.progress,
                            color: Colors.white,
                          ),
                        ),
                      );
                    },
                    errorWidget: (context, url, error) {
                      return Container(
                        color: Colors.black,
                        child: const Center(
                          child: Icon(
                            Icons.broken_image,
                            size: 100,
                            color: Colors.white,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                top: 40,
                right: 20,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      size: 24,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showVideoDialog({required _VideoSource source}) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.8),
      barrierDismissible: true,
      builder: (_) => _VideoPlayerDialog(source: source),
    );
  }

  Widget _buildSegmentedControl() {
    final filterValues = [
      FavoritesFilter.all,
      FavoritesFilter.recipes,
      FavoritesFilter.articles,
      FavoritesFilter.videos,
    ];
    final labels = ['All', 'Recipes', 'Articles', 'Videos'];
    final selectedIndex = filterValues.indexOf(_filter);

    final content = Row(
      children: List.generate(labels.length, (index) {
        final selected = index == selectedIndex;
        final chip = AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? CupertinoColors.activeBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: InkWell(
            onTap: () {
              setState(() {
                _filter = filterValues[index];
              });
            },
            borderRadius: BorderRadius.circular(30),
            child: Center(
              child: Text(
                labels[index],
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : const Color(0xFF1C1C1E),
                  fontSize: 14,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ),
        );
        return Expanded(child: chip);
      }),
    );

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(40),
        boxShadow: const [
          BoxShadow(
            color: Color(0x11000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: content,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final Color accentColor;

  const _SectionHeader({required this.label, required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }
}

class _FavoriteArticleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String imageUrl;
  final bool isFavorite;
  final VoidCallback onFavoriteToggle;
  final VoidCallback? onTap;

  const _FavoriteArticleCard({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.isFavorite,
    required this.onFavoriteToggle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    progressIndicatorBuilder: (context, url, downloadProgress) {
                      return Container(
                        color: Colors.grey[200],
                        child: Center(
                          child: CircularProgressIndicator(
                            value: downloadProgress.progress,
                          ),
                        ),
                      );
                    },
                    errorWidget: (context, url, error) {
                      return Container(
                        color: Colors.grey[200],
                        child: const Icon(Icons.broken_image, size: 50),
                      );
                    },
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: onFavoriteToggle,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        isFavorite
                            ? CupertinoIcons.heart_solid
                            : CupertinoIcons.heart,
                        color: isFavorite
                            ? CupertinoColors.systemRed
                            : const Color(0xFF8E8E93),
                        size: 19,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF8A8F98),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return card;

    return GestureDetector(onTap: onTap, child: card);
  }
}

Color _recipeBadgeColor(String badge) {
  Color base;
  switch (badge.toLowerCase()) {
    case 'breakfast':
      base = const Color(0xFFF5A623);
      break;
    case 'lunch':
      base = const Color(0xFF50E3C2);
      break;
    case 'dinner':
      base = const Color(0xFF4A90E2);
      break;
    case 'snack':
      base = const Color(0xFFBD10E0);
      break;
    case 'dessert':
      base = const Color(0xFFD0021B);
      break;
    default:
      base = CupertinoColors.activeBlue;
  }
  return Color.lerp(base, Colors.white, 0.25)!;
}

class _FavoriteRecipeCard extends StatelessWidget {
  final String title;
  final String badge;
  final String time;
  final String imageUrl;
  final bool isFavorite;
  final VoidCallback onFavoriteToggle;
  final VoidCallback? onTap;

  const _FavoriteRecipeCard({
    required this.title,
    required this.badge,
    required this.time,
    required this.imageUrl,
    required this.isFavorite,
    required this.onFavoriteToggle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    progressIndicatorBuilder: (context, url, downloadProgress) {
                      return Container(
                        color: Colors.grey[200],
                        child: Center(
                          child: CircularProgressIndicator(
                            value: downloadProgress.progress,
                          ),
                        ),
                      );
                    },
                    errorWidget: (context, url, error) {
                      return Container(
                        color: Colors.grey[200],
                        child: const Icon(Icons.broken_image, size: 50),
                      );
                    },
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: onFavoriteToggle,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        isFavorite
                            ? CupertinoIcons.heart_solid
                            : CupertinoIcons.heart,
                        color: isFavorite
                            ? CupertinoColors.systemRed
                            : Colors.grey[600],
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  badge,
                  style: TextStyle(
                    color: _recipeBadgeColor(badge),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  time,
                  style: const TextStyle(
                    color: Color(0xFF8A8F98),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return card;
    
    return GestureDetector(onTap: onTap, child: card);
  }
}

class _FavoriteVideoCard extends StatefulWidget {
  final String title;
  final String description;
  final String thumbnail;
  final _VideoSource source;
  final bool isFavorite;
  final VoidCallback onFavoriteToggle;
  final VoidCallback? onTap;

  const _FavoriteVideoCard({
    required this.title,
    required this.description,
    required this.thumbnail,
    required this.source,
    required this.isFavorite,
    required this.onFavoriteToggle,
    this.onTap,
  });

  @override
  State<_FavoriteVideoCard> createState() => _FavoriteVideoCardState();
}

class _FavoriteVideoCardState extends State<_FavoriteVideoCard> {
  VideoPlayerController? _controller;
  Duration? _duration;
  bool _isInitializing = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    if (_isInitializing) return;
    _isInitializing = true;
    try {
      final c = widget.source.isNetwork
          ? VideoPlayerController.networkUrl(Uri.parse(widget.source.path))
          : VideoPlayerController.asset(widget.source.path);
      await c.initialize();
      if (!mounted) {
        c.dispose();
        return;
      }
      setState(() {
        _controller = c;
        _duration = c.value.duration;
      });
    } catch (_) {
      // ignore errors; duration badge simply stays hidden
    } finally {
      _isInitializing = false;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final m = two(d.inMinutes.remainder(60));
    final s = two(d.inSeconds.remainder(60));
    final h = d.inHours;
    return h > 0 ? '${two(h)}:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: widget.thumbnail,
                    fit: BoxFit.cover,
                    progressIndicatorBuilder: (context, url, downloadProgress) {
                      return Container(
                        color: Colors.grey[200],
                        child: Center(
                          child: CircularProgressIndicator(
                            value: downloadProgress.progress,
                          ),
                        ),
                      );
                    },
                    errorWidget: (context, url, error) {
                      return Container(
                        color: Colors.grey[200],
                        child: const Icon(Icons.broken_image, size: 50),
                      );
                    },
                  ),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black45],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.black87,
                        size: 28,
                      ),
                    ),
                  ),
                  if (_duration != null)
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC3D2B1F),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _fmt(_duration!),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: GestureDetector(
                      onTap: widget.onFavoriteToggle,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          widget.isFavorite
                              ? CupertinoIcons.heart_solid
                              : CupertinoIcons.heart,
                          color: widget.isFavorite
                              ? CupertinoColors.systemRed
                              : const Color(0xFF8E8E93),
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.description,
                  style: const TextStyle(
                    color: Color(0xFF8A8F98),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return GestureDetector(onTap: widget.onTap, child: card);
  }
}

class _VideoSource {
  final String path;
  final bool isNetwork;
  const _VideoSource._(this.path, this.isNetwork);
  const _VideoSource.asset(String path) : this._(path, false);
}

class _VideoPlayerDialog extends StatefulWidget {
  final _VideoSource source;
  const _VideoPlayerDialog({required this.source});

  @override
  State<_VideoPlayerDialog> createState() => _VideoPlayerDialogState();
}

class _VideoPlayerDialogState extends State<_VideoPlayerDialog> {
  VideoPlayerController? _controller;
  bool _ready = false;
  double _overlayOpacity = 0.0;
  IconData? _overlayIcon;
  Timer? _overlayTimer;
  bool _wasPlayingBeforeBoost = false;
  final bool _isDragging = false;
  Timer? _progressTimer;
  double _progressBarOpacity = 1.0;
  Timer? _progressBarHideTimer;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final c = widget.source.isNetwork
        ? VideoPlayerController.networkUrl(Uri.parse(widget.source.path))
        : VideoPlayerController.asset(widget.source.path);
    await c.initialize();
    if (!mounted) {
      c.dispose();
      return;
    }
    setState(() {
      _controller = c;
      _ready = true;
    });

    _controller!.addListener(_updateProgress);

    await Future.delayed(const Duration(milliseconds: 150));
    if (mounted && _controller != null && _controller!.value.isInitialized) {
      await _controller!.play();
      setState(() {
        _progressBarOpacity = 1.0;
      });
    }

    _startProgressTimer();
  }

  void _updateProgress() {
    if (!mounted || _controller == null || !_controller!.value.isInitialized) {
      return;
    }
    if (!_isDragging) {
      setState(() {});
    }
  }

  void _startProgressTimer() {
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted ||
          _controller == null ||
          !_controller!.value.isInitialized) {
        timer.cancel();
        return;
      }
      if (!_isDragging) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _controller?.removeListener(_updateProgress);
    _controller?.dispose();
    _overlayTimer?.cancel();
    _progressTimer?.cancel();
    _progressBarHideTimer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  void _showOverlay(IconData icon) {
    _overlayTimer?.cancel();
    setState(() {
      _overlayIcon = icon;
      _overlayOpacity = 1.0;
    });
    _overlayTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _overlayOpacity = 0.0;
      });
    });
  }

  void _showProgressBar({bool allowAutoHide = true}) {
    setState(() {
      _progressBarOpacity = 1.0;
    });
  }

  void _togglePlayPause() {
    if (!(_controller?.value.isInitialized ?? false)) return;
    _showProgressBar();
    if (_controller!.value.isPlaying) {
      _controller!.pause();
      _showOverlay(Icons.pause);
    } else {
      _controller!.play();
      _showOverlay(Icons.play_arrow);
    }
  }

  void _seekRelative(Duration delta) {
    if (!(_controller?.value.isInitialized ?? false)) return;
    _showProgressBar(allowAutoHide: true);
    final total = _controller!.value.duration;
    var newPos = _controller!.value.position + delta;
    if (newPos < Duration.zero) newPos = Duration.zero;
    if (newPos > total) newPos = total;
    _controller!.seekTo(newPos);
    _showOverlay(delta.isNegative ? Icons.replay_10 : Icons.forward_10);
  }

  void _setSpeed(double speed) {
    if (!(_controller?.value.isInitialized ?? false)) return;
    if (speed > 1.0) {
      _wasPlayingBeforeBoost = _controller!.value.isPlaying;
      if (!_controller!.value.isPlaying) {
        _controller!.play();
      }
    } else {
      if (!_wasPlayingBeforeBoost) {
        _controller!.pause();
      }
      _wasPlayingBeforeBoost = false;
    }
    Future.microtask(() {
      if (mounted && _controller != null && _controller!.value.isInitialized) {
        _controller!.setPlaybackSpeed(speed);
      }
    });
    _showOverlay(
      speed > 1.0
          ? Icons.speed
          : (_controller!.value.isPlaying ? Icons.play_arrow : Icons.pause),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final screenWidth = screenSize.width;
    final screenHeight = screenSize.height;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: _ready && _controller != null
          ? LayoutBuilder(
              builder: (context, constraints) {
                final aspectRatio = _controller!.value.aspectRatio;
                final isHorizontal = aspectRatio > 1.0;

                double dialogWidth;
                double dialogHeight;

                if (isHorizontal) {
                  dialogWidth = screenWidth * 0.95;
                  dialogHeight = dialogWidth / aspectRatio;
                  if (dialogHeight > screenHeight * 0.85) {
                    dialogHeight = screenHeight * 0.85;
                    dialogWidth = dialogHeight * aspectRatio;
                  }
                } else {
                  dialogHeight = screenHeight * 0.7;
                  dialogWidth = dialogHeight * aspectRatio;
                  if (dialogWidth > screenWidth * 0.95) {
                    dialogWidth = screenWidth * 0.95;
                    dialogHeight = dialogWidth / aspectRatio;
                  }
                }

                return Container(
                  width: dialogWidth,
                  height: dialogHeight,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: AspectRatio(
                          aspectRatio: aspectRatio,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              VideoPlayer(_controller!),
                              AnimatedOpacity(
                                duration: const Duration(milliseconds: 200),
                                opacity: _overlayOpacity,
                                child: Center(
                                  child: Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.6),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      _overlayIcon ?? Icons.play_arrow,
                                      color: Colors.white,
                                      size: 32,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: AnimatedOpacity(
                                  opacity: _progressBarOpacity,
                                  duration: const Duration(milliseconds: 300),
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      final progress =
                                          _controller!
                                                  .value
                                                  .duration
                                                  .inMilliseconds >
                                              0
                                          ? (_controller!
                                                        .value
                                                        .position
                                                        .inMilliseconds /
                                                    _controller!
                                                        .value
                                                        .duration
                                                        .inMilliseconds)
                                                .clamp(0.0, 1.0)
                                          : 0.0;
                                      return GestureDetector(
                                        onTapDown: (details) {
                                          _showProgressBar(allowAutoHide: true);
                                          final width = constraints.maxWidth;
                                          final tapPosition = details
                                              .localPosition
                                              .dx
                                              .clamp(0.0, width);
                                          final tapProgress =
                                              tapPosition / width;
                                          final duration =
                                              _controller!.value.duration;
                                          if (duration.inMilliseconds > 0) {
                                            final position = Duration(
                                              milliseconds:
                                                  (tapProgress *
                                                          duration
                                                              .inMilliseconds)
                                                      .round(),
                                            );
                                            _controller!.seekTo(position);
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.only(
                                            left: 16,
                                            right: 16,
                                            bottom: 8,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    _controller!
                                                                .value
                                                                .duration
                                                                .inMilliseconds >
                                                            0
                                                        ? _formatDuration(
                                                            _controller!
                                                                .value
                                                                .position,
                                                          )
                                                        : '00:00',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  Text(
                                                    _controller!
                                                                .value
                                                                .duration
                                                                .inMilliseconds >
                                                            0
                                                        ? _formatDuration(
                                                            _controller!
                                                                .value
                                                                .duration,
                                                          )
                                                        : '00:00',
                                                    style: TextStyle(
                                                      color: Colors.white
                                                          .withValues(alpha: 0.6),
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w400,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Stack(
                                                children: [
                                                  Container(
                                                    width: double.infinity,
                                                    height: 3.0,
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withValues(alpha: 0.3),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            1.5,
                                                          ),
                                                    ),
                                                  ),
                                                  FractionallySizedBox(
                                                    widthFactor: progress,
                                                    child: Container(
                                                      height: 3.0,
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              1.5,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                                  Positioned(
                                                    left:
                                                        (constraints.maxWidth -
                                                                32) *
                                                            progress -
                                                        4,
                                                    top: -2.5,
                                                    child: Container(
                                                      width: 8.0,
                                                      height: 8.0,
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                bottom: 50,
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final width = constraints.maxWidth;
                                    return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        _showProgressBar(allowAutoHide: true);
                                        _togglePlayPause();
                                      },
                                      onDoubleTap: () {},
                                      onDoubleTapDown: (details) {
                                        final dx = details.localPosition.dx;
                                        const seekStep = Duration(seconds: 10);
                                        if (dx < width / 2) {
                                          _seekRelative(-seekStep);
                                        } else {
                                          _seekRelative(seekStep);
                                        }
                                      },
                                      onLongPressStart: (_) {
                                        _showProgressBar(allowAutoHide: true);
                                        _setSpeed(2.0);
                                      },
                                      onLongPressEnd: (_) => _setSpeed(1.0),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            )
          : const Center(child: CircularProgressIndicator(color: Colors.white)),
    );
  }
}
