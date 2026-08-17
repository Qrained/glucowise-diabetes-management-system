import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/patient/setting/view_nutritionist_profile_page.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';

class SelectNutritionistPage extends StatefulWidget {
  final int patientId;

  const SelectNutritionistPage({super.key, required this.patientId});

  @override
  State<SelectNutritionistPage> createState() => _SelectNutritionistPageState();
}

class _SelectNutritionistPageState extends State<SelectNutritionistPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  double? _minRating;

  // API data
  List<Map<String, dynamic>> _allNutritionists = [];
  bool _isLoading = true;
  String? _errorMessage;

  // Selected nutritionist state
  Map<String, dynamic>? _selectedNutritionist;
  bool _isLoadingSelected = true;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _checkSelectedNutritionist();
  }

  Future<void> _checkSelectedNutritionist() async {
    setState(() {
      _isLoadingSelected = true;
    });

    try {
      final selected = await ApiService.getSelectedNutritionist(
        widget.patientId,
      );

      if (mounted) {
        setState(() {
          _selectedNutritionist = selected;
          _isLoadingSelected = false;
        });

        // Always load all nutritionists so users can view all profiles
        _loadNutritionists();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingSelected = false;
          _isLoading = false;
        });
        // If error, still allow selection
        _loadNutritionists();
      }
    }
  }

  Future<void> _loadNutritionists() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final nutritionists = await ApiService.getNutritionists();

      // Map API response to expected format
      final mappedNutritionists = nutritionists.map((n) {
        return {
          'id': n['id'],
          'name': n['name'] ?? n['full_name'] ?? 'Unknown',
          'rating': (n['rating'] as num?)?.toDouble() ?? 0.0,
          'specializations': n['specializations'] ?? '',
          'specializations_list':
              (n['specializations_list'] as List?)?.cast<String>() ?? [],
          'experiences':
              (n['experiences'] as List?)
                  ?.map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [],
          'profile_image': n['profile_image'],
          'email': n['email'],
          'phone': n['phone'],
          'qualification': n['qualification'],
          'total_reviews': n['total_reviews'] ?? 0,
          'about': n['about'] ?? '',
        };
      }).toList();

      setState(() {
        _allNutritionists = mappedNutritionists;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load nutritionists: $e';
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase();
    });
  }

  Future<void> _openNutritionistProfile(
    Map<String, dynamic> nutritionist,
  ) async {
    final bool isViewOnly = _selectedNutritionist != null;

    final didSelect = await Navigator.of(context).push<bool>(
      SwipeablePageRoute.create(
        builder: (_) => ViewNutritionistProfilePage(
          nutritionistId: (nutritionist['id'] as int?) ?? 0,
          patientId: widget.patientId,
          isViewOnly: isViewOnly,
        ),
      ),
    );

    // Reload nutritionists list to get updated ratings after potential review
    if (mounted) {
      _loadNutritionists();
    }

    if (didSelect == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  List<Map<String, dynamic>> get _filteredNutritionists {
    final filtered = _allNutritionists.where((nutritionist) {
      // Search filter
      final nameMatch = nutritionist['name'].toString().toLowerCase().contains(
        _searchQuery,
      );
      final specializationMatch = nutritionist['specializations']
          .toString()
          .toLowerCase()
          .contains(_searchQuery);
      final searchMatch =
          _searchQuery.isEmpty || nameMatch || specializationMatch;

      // Rating filter - ensure proper type conversion
      bool ratingMatch = true;
      if (_minRating != null) {
        final nutritionistRating = (nutritionist['rating'] as num).toDouble();
        ratingMatch = nutritionistRating >= _minRating!;
      }

      return searchMatch && ratingMatch;
    }).toList();

    // Sort by rating (highest first, lowest at bottom)
    filtered.sort((a, b) {
      final ratingA = (a['rating'] as num).toDouble();
      final ratingB = (b['rating'] as num).toDouble();
      return ratingB.compareTo(ratingA); // Descending order
    });

    return filtered;
  }

  void _showFilterDialog() {
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text(
          'Filter by Rating',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.08,
            color: Color(0xFF8E8E93),
          ),
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _minRating = null;
              });
              Navigator.of(context).pop();
            },
            isDefaultAction: _minRating == null,
            child: const Text(
              'All Ratings',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.38,
                color: Color(0xFF007AFF),
              ),
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _minRating = 4.5;
              });
              Navigator.of(context).pop();
            },
            isDefaultAction: _minRating == 4.5,
            child: const Text(
              '4.5 and above',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.38,
                color: Color(0xFF007AFF),
              ),
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _minRating = 4.0;
              });
              Navigator.of(context).pop();
            },
            isDefaultAction: _minRating == 4.0,
            child: const Text(
              '4.0 and above',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.38,
                color: Color(0xFF007AFF),
              ),
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _minRating = 3.5;
              });
              Navigator.of(context).pop();
            },
            isDefaultAction: _minRating == 3.5,
            child: const Text(
              '3.5 and above',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.38,
                color: Color(0xFF007AFF),
              ),
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _minRating = 3.0;
              });
              Navigator.of(context).pop();
            },
            isDefaultAction: _minRating == 3.0,
            child: const Text(
              '3.0 and above',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.38,
                color: Color(0xFF007AFF),
              ),
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.38,
              color: Color(0xFF007AFF),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int? selectedId =
        (_selectedNutritionist?['id'] as num?)?.toInt() ??
        (_selectedNutritionist?['nutritionistId'] as num?)?.toInt();

    final String? selectedName = _selectedNutritionist?['name']?.toString();
    final bool hasSelection = selectedId != null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Find a Nutritionist',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: Color(0xFF1C1C1E),
            decoration: TextDecoration.none,
          ),
        ),
        centerTitle: true,
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            onPressed: _showFilterDialog,
            child: Icon(
              CupertinoIcons.slider_horizontal_3,
              color: _minRating != null
                  ? CupertinoColors.activeBlue
                  : const Color(0xFF1C1C1E),
              size: 24,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_isLoadingSelected) const LinearProgressIndicator(minHeight: 2),
          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: CupertinoTextField(
                controller: _searchController,
                placeholder: 'Search by name or specialization...',
                placeholderStyle: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 15,
                ),
                prefix: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Icon(
                    CupertinoIcons.search,
                    color: const Color(0xFF8E8E93),
                    size: 20,
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(),
                style: const TextStyle(fontSize: 15, color: Color(0xFF1C1C1E)),
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value.toLowerCase();
                  });
                },
              ),
            ),
          ),

          if (hasSelection)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F0FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  selectedName != null
                      ? 'You have already selected $selectedName. You can view other profiles, but selection is disabled until you cancel from your nutritionist profile.'
                      : 'You have already selected a nutritionist. You can view other profiles, but selection is disabled until you cancel.',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF0F3D8C),
                  ),
                ),
              ),
            ),

          // Nutritionist List
          Expanded(
            child: _isLoading
                ? const Center(child: CupertinoActivityIndicator())
                : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            CupertinoIcons.exclamationmark_triangle,
                            size: 48,
                            color: CupertinoColors.systemRed,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Error loading nutritionists',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1C1C1E),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _errorMessage!,
                            style: TextStyle(
                              fontSize: 15,
                              color: const Color(0xFF6E6E73),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          CupertinoButton(
                            onPressed: _loadNutritionists,
                            color: CupertinoColors.activeBlue,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _filteredNutritionists.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            CupertinoIcons.search,
                            size: 48,
                            color: const Color(0xFF8E8E93),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No nutritionists found',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1C1C1E),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Try adjusting your search or filters',
                            style: TextStyle(
                              fontSize: 15,
                              color: const Color(0xFF6E6E73),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    itemCount: _filteredNutritionists.length,
                    itemBuilder: (context, index) {
                      final nutritionist = _filteredNutritionists[index];
                      return _NutritionistCard(
                        name: nutritionist['name'],
                        rating: nutritionist['rating'],
                        specializations: nutritionist['specializations'],
                        imageUrl: nutritionist['profile_image'],
                        onViewProfile: () =>
                            _openNutritionistProfile(nutritionist),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// Nutritionist Card Widget
class _NutritionistCard extends StatelessWidget {
  final String name;
  final double rating;
  final String specializations;
  final String? imageUrl;
  final VoidCallback onViewProfile;

  const _NutritionistCard({
    required this.name,
    required this.rating,
    required this.specializations,
    this.imageUrl,
    required this.onViewProfile,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFF2F4F7),
            ),
            child: ClipOval(
              child: imageUrl != null && imageUrl!.isNotEmpty
                  ? Image.network(
                      '${ApiConfig.baseUrl}/uploads/profile_images/$imageUrl',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        CupertinoIcons.person_crop_circle,
                        size: 34,
                        color: Color(0xFF8E8E93),
                      ),
                    )
                  : const Icon(
                      CupertinoIcons.person_crop_circle,
                      size: 34,
                      color: Color(0xFF8E8E93),
                    ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  specializations.isNotEmpty
                      ? specializations
                      : 'General Nutrition',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF6E6E73),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.star_fill,
                      color: CupertinoColors.systemYellow,
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      rating.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 16,
                  ),
                  color: CupertinoColors.activeBlue,
                  borderRadius: BorderRadius.circular(14),
                  onPressed: onViewProfile,
                  child: const Text(
                    'View Profile',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: Colors.white,
                    ),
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
