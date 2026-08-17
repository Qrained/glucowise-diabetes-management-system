import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:intl/intl.dart';

class ViewNutritionistProfilePage extends StatefulWidget {
  final int nutritionistId;
  final int? patientId;
  final bool isViewOnly;

  const ViewNutritionistProfilePage({
    super.key,
    required this.nutritionistId,
    this.patientId,
    this.isViewOnly = false,
  });

  @override
  State<ViewNutritionistProfilePage> createState() =>
      _ViewNutritionistProfilePageState();
}

class _ViewNutritionistProfilePageState
    extends State<ViewNutritionistProfilePage> {
  late Future<List<Map<String, dynamic>>> _reviewsFuture;
  bool _isSelecting = false;
  bool _isCancelling = false;
  Map<String, dynamic>? _selectedNutritionist;
  Map<String, dynamic>? _profileData;
  bool _isLoadingProfile = true;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
    _loadReviews();

    // Check if this is the selected nutritionist
    if (widget.patientId != null) {
      _checkSelectedNutritionist();
    }
  }

  void _loadReviews() {
    setState(() {
      _reviewsFuture = ApiService.getNutritionistReviews(
        widget.nutritionistId,
      ).catchError((_) => <Map<String, dynamic>>[]);
    });
  }

  Future<void> _loadProfileData() async {
    setState(() {
      _isLoadingProfile = true;
    });

    try {
      final profile = await ApiService.getNutritionistProfile(
        widget.nutritionistId,
      );
      
      if (mounted) {
        setState(() {
          _profileData = profile;
          _isLoadingProfile = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading nutritionist profile: $e');
      if (mounted) {
        setState(() {
          _isLoadingProfile = false;
        });
      }
    }
  }

  List<String> get specializationList {
    if (_profileData == null) return [];
    
    final specializationsList = _profileData!['specializations_list'] as List?;
    if (specializationsList != null && specializationsList.isNotEmpty) {
      return List<String>.from(specializationsList);
    }
    
    final specializations = _profileData!['specializations'] as String?;
    if (specializations == null || specializations.trim().isEmpty) {
      return [];
    }
    
    return specializations
        .split(',')
        .map((e) => e.trim())
        .where((element) => element.isNotEmpty)
        .toList();
  }

  List<Map<String, dynamic>> get experiences {
    if (_profileData == null) return [];
    final exp = _profileData!['experiences'];
    if (exp is List) {
      return List<Map<String, dynamic>>.from(exp);
    }
    return [];
  }

  Future<void> _checkSelectedNutritionist() async {
    try {
      final selected = await ApiService.getSelectedNutritionist(
        widget.patientId!,
      );
      if (mounted) {
        setState(() {
          _selectedNutritionist = selected;
        });
      }
    } catch (e) {
      // Silently handle error
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingProfile) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F3F7),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leadingWidth: 90,
          leading: const IOSBackButton(),
        ),
        body: const Center(
          child: CupertinoActivityIndicator(),
        ),
      );
    }

    if (_profileData == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F3F7),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leadingWidth: 90,
          leading: const IOSBackButton(),
        ),
        body: const Center(
          child: Text('Failed to load nutritionist profile'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF2F3F7),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: IOSBackButton(
          onPressed: () => Navigator.of(context).pop(),
          showLabel: true,
        ),
        title: const Text(
          'Nutritionist Profile',
          style: TextStyle(
            color: Color(0xFF1C1C1E),
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _buildHeaderCard(),
                  const SizedBox(height: 20),
                  _buildAboutCard(),
                  const SizedBox(height: 16),
                  _buildSpecializationsCard(),
                  const SizedBox(height: 16),
                  _buildExperienceCard(),
                  const SizedBox(height: 16),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _reviewsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return _buildSectionCard(
                          title: 'Patient Reviews',
                          child: const Center(
                            child: CupertinoActivityIndicator(),
                          ),
                          trailing: CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () {},
                            child: const Text(
                              'See All',
                              style: TextStyle(
                                color: CupertinoColors.systemBlue,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        );
                      }

                      final reviews = snapshot.data ?? [];
                      return _buildReviewsCard(reviews);
                    },
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Builder(
                      builder: (_) {
                        final currentSelectedId =
                            (_selectedNutritionist?['id'] as num?)?.toInt() ??
                            (_selectedNutritionist?['nutritionistId'] as num?)
                                ?.toInt();

                        final bool isThisSelected =
                            currentSelectedId != null &&
                            currentSelectedId == widget.nutritionistId;
                        final bool hasSelection = currentSelectedId != null;

                        if (isThisSelected) {
                          return CupertinoButton(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            borderRadius: BorderRadius.circular(18),
                            color: Colors.red,
                            onPressed: widget.patientId == null || _isCancelling
                                ? null
                                : _cancelNutritionist,
                            child: _isCancelling
                                ? const CupertinoActivityIndicator(
                                    color: Colors.white,
                                  )
                                : const Text(
                                    'Cancel Selection',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                          );
                        }

                        if (hasSelection || widget.isViewOnly) {
                          return CupertinoButton(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            borderRadius: BorderRadius.circular(18),
                            color: const Color(0xFF8E8E93),
                            onPressed: null,
                            child: const Text(
                              'Already Selected',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          );
                        }

                        return CupertinoButton(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          borderRadius: BorderRadius.circular(18),
                          color: CupertinoColors.activeBlue,
                          onPressed: widget.patientId == null || _isSelecting
                              ? null
                              : _selectNutritionist,
                          child: _isSelecting
                              ? const CupertinoActivityIndicator(
                                  color: Colors.white,
                                )
                              : const Text(
                                  'Select Nutritionist',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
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
  }

  Future<void> _selectNutritionist() async {
    if (widget.patientId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in again to select a nutritionist.'),
        ),
      );
      return;
    }

    // Check if patient already has a selected nutritionist
    try {
      final selected = await ApiService.getSelectedNutritionist(
        widget.patientId!,
      );
      if (selected != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'You already have a selected nutritionist. Please cancel the current selection first.',
              ),
            ),
          );
        }
        return;
      }
    } catch (e) {
      // Continue with selection if check fails
    }

    setState(() => _isSelecting = true);

    try {
      await ApiService.selectNutritionist(
        patientId: widget.patientId!,
        nutritionistId: widget.nutritionistId,
      );
      if (!mounted) return;
      setState(() => _isSelecting = false);
      
      final name = _profileData?['name'] as String? ?? 'nutritionist';
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('You selected $name as your nutritionist.'),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSelecting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to select nutritionist: $e')),
      );
    }
  }

  Future<void> _cancelNutritionist() async {
    if (widget.patientId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in again to cancel selection.'),
        ),
      );
      return;
    }

    setState(() => _isCancelling = true);

    try {
      await ApiService.cancelNutritionistSelection(widget.patientId!);
      if (!mounted) return;
      setState(() {
        _isCancelling = false;
        _selectedNutritionist = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nutritionist selection cancelled successfully.'),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCancelling = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to cancel selection: $e')));
    }
  }

  Widget _buildHeaderCard() {
    if (_profileData == null) return const SizedBox.shrink();
    
    final name = _profileData!['name'] as String? ?? 'Nutritionist';
    final qualification = _profileData!['qualification'] as String?;
    final rating = (_profileData!['rating'] as num?)?.toDouble() ?? 0.0;
    final totalReviews = (_profileData!['total_reviews'] as num?)?.toInt() ?? 0;
    
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFF7F9FB)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 25,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF6AB4F7).withValues(alpha: 0.1),
              border: Border.all(
                color: const Color(0xFF6AB4F7),
                width: 2,
              ),
            ),
            child: const Icon(
              CupertinoIcons.person_fill,
              size: 50,
              color: Color(0xFF6AB4F7),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  qualification?.isNotEmpty == true 
                      ? qualification! 
                      : 'Nutritionist',
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF6E6E73),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  rating.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 6),
                Row(children: _buildRatingStars(rating)),
                const SizedBox(height: 6),
                Text(
                  '$totalReviews reviews',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF6E6E73),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutCard() {
    if (_profileData == null) return const SizedBox.shrink();
    
    final about = _profileData!['about'] as String? ?? '';
    
    return _buildSectionCard(
      title: 'About',
      child: Text(
        about.isNotEmpty 
            ? about 
            : 'No information provided yet.',
        style: TextStyle(
          fontSize: 15,
          height: 1.45,
          color: about.isNotEmpty 
              ? const Color(0xFF3C3C43) 
              : const Color(0xFF9E9E9E),
          fontStyle: about.isNotEmpty ? FontStyle.normal : FontStyle.italic,
        ),
        textAlign: about.isNotEmpty ? TextAlign.justify : TextAlign.center,
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1C1C1E),
                ),
              ),
              const Spacer(),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildSpecializationsCard() {
    final chips =
        (specializationList.isEmpty
                ? ['General Nutrition']
                : specializationList)
            .map(
              (item) => Chip(
                label: Text(
                  item,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                backgroundColor: const Color(0xFFE6F0FF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFD0E3FF)),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            )
            .toList();

    return _buildSectionCard(
      title: 'Specializations',
      child: Wrap(spacing: 8, runSpacing: 8, children: chips),
    );
  }

  Widget _buildExperienceCard() {
    final experiencesList = experiences;
    
    if (experiencesList.isEmpty) {
      return _buildSectionCard(
        title: 'Experience & Education',
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'No experience or education information provided yet.',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF9E9E9E),
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return _buildSectionCard(
      title: 'Experience & Education',
      child: Column(
        children: experiencesList
            .map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: item['type'] == 'education'
                            ? const Color(0xFFE8F2FF)
                            : const Color(0xFFE6FFF3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        (item['type'] == 'education')
                            ? CupertinoIcons.book_fill
                            : CupertinoIcons.briefcase_fill,
                        size: 18,
                        color: item['type'] == 'education'
                            ? const Color(0xFF2E63FF)
                            : const Color(0xFF0F8D4E),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title (e.g., "Senior Nutritionist" or "M.Sc. Nutrition")
                          Text(
                            item['title']?.toString() ?? '—',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Institution (e.g., "Health Clinic" or "University of Health")
                          if (item['institution'] != null && 
                              item['institution'].toString().isNotEmpty)
                            Text(
                              item['institution'].toString(),
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF6E6E73),
                              ),
                            ),
                          // Duration (e.g., "2020-2024" or "2018-2020")
                          if (item['duration'] != null && 
                              item['duration'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                item['duration'].toString(),
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF8E8E93),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  String _formatIOSDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return '';
    try {
      final date = DateTime.parse(dateString);
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      final month = months[date.month - 1];
      final hour = date.hour.toString().padLeft(2, '0');
      final minute = date.minute.toString().padLeft(2, '0');
      return '$month ${date.day}, ${date.year} — $hour:$minute';
    } catch (_) {
      return dateString;
    }
  }

  String _formatReviewDate(dynamic dateValue) {
    if (dateValue == null) return '';
    
    try {
      DateTime date;
      if (dateValue is DateTime) {
        date = dateValue;
      } else {
        date = DateTime.parse(dateValue.toString());
      }
      
      final now = DateTime.now();
      final difference = now.difference(date);
      
      if (difference.inDays < 1) {
        return 'Today';
      } else if (difference.inDays < 2) {
        return 'Yesterday';
      } else if (difference.inDays < 7) {
        return '${difference.inDays} days ago';
      } else if (difference.inDays < 30) {
        return DateFormat('MMM d').format(date);
      } else {
        return DateFormat('MMM d, y').format(date);
      }
    } catch (e) {
      return '';
    }
  }

  Widget _buildReviewAvatar(String? imageName, {double radius = 24}) {
    if (imageName == null || imageName.isEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: const Color(0xFFE5E5EA),
        child: const Icon(
          CupertinoIcons.person_circle_fill,
          color: Color(0xFF6E6E73),
        ),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFE5E5EA),
      child: ClipOval(
        child: Image.network(
          '${ApiConfig.baseUrl}/uploads/profile_images/$imageName',
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const Icon(
            CupertinoIcons.person_circle_fill,
            color: Color(0xFF6E6E73),
          ),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const CupertinoActivityIndicator(radius: 8);
          },
        ),
      ),
    );
  }

  List<Widget> _buildRatingStars(double rating, {double size = 16}) {
    final clamped = rating.clamp(0, 5);
    return List.generate(5, (index) {
      final starPosition = index + 1;
      IconData icon;
      if (clamped >= starPosition) {
        icon = CupertinoIcons.star_fill;
      } else if (clamped > starPosition - 1 && clamped < starPosition) {
        icon = CupertinoIcons.star_lefthalf_fill;
      } else {
        icon = CupertinoIcons.star;
      }
      return Padding(
        padding: EdgeInsets.only(right: index == 4 ? 0 : 4),
        child: Icon(icon, size: size, color: CupertinoColors.systemYellow),
      );
    });
  }

  Widget _buildReviewsCard(List<Map<String, dynamic>> reviews) {
    final hasReviews = reviews.isNotEmpty;

    return _buildSectionCard(
      title: 'Patient Reviews',
      trailing: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () => _showAllReviews(reviews),
        child: const Text(
          'See All',
          style: TextStyle(
            color: CupertinoColors.systemBlue,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      child: hasReviews
          ? Column(
              children: reviews
                  .map(
                    (review) => Container(
                      padding: const EdgeInsets.all(20),
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9F9F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildReviewAvatar(
                            review['patient_profile_image']?.toString(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        review['patient_name']?.toString() ??
                                            'Patient',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (review['created_at'] != null)
                                      Text(
                                        _formatReviewDate(review['created_at']),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF6E6E73),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: _buildRatingStars(
                                    double.tryParse(
                                          review['rating']?.toString() ?? '0',
                                        ) ??
                                        0,
                                    size: 14,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  review['review_text']?.toString() ??
                                      'No comments provided.',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.4,
                                    color: Color(0xFF3C3C43),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            )
          : const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No reviews yet. Be the first to share your experience!',
                style: TextStyle(fontSize: 14, color: Color(0xFF6E6E73)),
                textAlign: TextAlign.center,
              ),
            ),
    );
  }

  void _showAllReviews(List<Map<String, dynamic>> reviews) {
    showCupertinoDialog(
      context: context,
      builder: (_) => CupertinoTheme(
        data: CupertinoTheme.of(context).copyWith(
          textTheme: CupertinoTextThemeData(
            textStyle: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 15,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.2,
              color: Color(0xFF1C1C1E),
            ),
            navTitleTextStyle: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
              color: Color(0xFF1C1C1E),
            ),
            navLargeTitleTextStyle: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 34,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: Color(0xFF1C1C1E),
            ),
            actionTextStyle: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.4,
              color: CupertinoColors.activeBlue,
            ),
          ),
        ),
        child: Center(
          child: CupertinoPopupSurface(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 380, maxHeight: 520),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 30,
                    spreadRadius: -10,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: DefaultTextStyle(
                style: const TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.2,
                  height: 1.35,
                  color: Color(0xFF1C1C1E),
                  decoration: TextDecoration.none,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Patient Reviews',
                              style: const TextStyle(
                                fontFamily: '.SF Pro Text',
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                                color: Color(0xFF111827),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            child: const Icon(
                              CupertinoIcons.xmark,
                              color: Color(0xFF8E8E93),
                              size: 20,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Real experiences shared by patients',
                      style: const TextStyle(
                        fontFamily: '.SF Pro Text',
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.1,
                        color: Color(0xFF6E6E73),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: reviews.isEmpty
                          ? Center(
                              child: Text(
                                'No reviews yet.',
                                style: const TextStyle(
                                  fontFamily: '.SF Pro Text',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w400,
                                  letterSpacing: -0.2,
                                  color: Color(0xFF6E6E73),
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: reviews.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(height: 16),
                              itemBuilder: (_, index) {
                                final review = reviews[index];
                                final ratingValue =
                                    double.tryParse(
                                      review['rating']?.toString() ?? '0',
                                    ) ??
                                    0;
                                final reviewerImage =
                                    review['patient_profile_image']?.toString();
                                final createdAt =
                                    review['created_at']?.toString() ?? '';
                                return Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.05),
                                        blurRadius: 30,
                                        spreadRadius: -10,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _buildReviewAvatar(
                                        reviewerImage,
                                        radius: 24,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    review['patient_name']
                                                            ?.toString() ??
                                                        'Patient',
                                                    style: const TextStyle(
                                                      fontFamily:
                                                          '.SF Pro Text',
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      letterSpacing: -0.2,
                                                      color: Color(0xFF111827),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  _formatIOSDate(createdAt),
                                                  style: const TextStyle(
                                                    fontFamily: '.SF Pro Text',
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w400,
                                                    letterSpacing: -0.1,
                                                    color: Color(0xFF8E8E93),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: _buildRatingStars(
                                                ratingValue,
                                                size: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              review['review_text']
                                                      ?.toString() ??
                                                  'No comments provided.',
                                              style: const TextStyle(
                                                fontFamily: '.SF Pro Text',
                                                fontSize: 15,
                                                fontWeight: FontWeight.w400,
                                                height: 1.35,
                                                letterSpacing: -0.2,
                                                color: Color(0xFF1C1C1E),
                                              ),
                                              textAlign: TextAlign.left,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
