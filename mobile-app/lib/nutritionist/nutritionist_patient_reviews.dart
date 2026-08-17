import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:intl/intl.dart';

class NutritionistPatientReviews extends StatefulWidget {
  final int nutritionistId;
  
  const NutritionistPatientReviews({
    super.key,
    required this.nutritionistId,
  });

  @override
  State<NutritionistPatientReviews> createState() =>
      _NutritionistPatientReviewsState();
}

class _NutritionistPatientReviewsState
    extends State<NutritionistPatientReviews> {
  String _selectedSort = 'Most Recent';
  int? _selectedRatingFilter; // null means "All", otherwise filter by rating
  
  List<Review> _allReviews = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      debugPrint('Loading reviews for nutritionistId: ${widget.nutritionistId}');
      final reviewsData = await ApiService.getNutritionistReviews(
        widget.nutritionistId,
      );
      debugPrint('Received ${reviewsData.length} reviews from API');

      final reviews = reviewsData.map((r) {
        final createdAt = DateTime.tryParse(r['created_at']?.toString() ?? '');
        
        // Parse rating - keep as double (was incorrectly converting to int)
        double rating = 0.0;
        final ratingValue = r['rating'];
        if (ratingValue != null) {
          if (ratingValue is num) {
            rating = ratingValue.toDouble();
          } else if (ratingValue is String) {
            rating = double.tryParse(ratingValue) ?? 0.0;
          }
        }
        
        return Review(
          reviewerName: r['patient_name']?.toString() ?? 'Anonymous',
          date: createdAt != null
            ? DateFormat('MMMM d, y').format(createdAt)
            : 'Unknown date',
          rating: rating,
          reviewText: r['review_text']?.toString() ?? '',
        );
      }).toList();

      if (mounted) {
        setState(() {
          _allReviews = reviews;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading reviews: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load reviews: $e';
          _isLoading = false;
        });
      }
    }
  }

  // Get filtered and sorted reviews
  List<Review> get _reviews {
    List<Review> filtered = _allReviews;

    // Apply rating filter
    if (_selectedRatingFilter != null) {
      filtered = filtered
          .where((review) => review.rating == _selectedRatingFilter)
          .toList();
    }

    // Apply sort
    switch (_selectedSort) {
      case 'Most Recent':
        // Already sorted by date (most recent first in the list)
        break;
      case 'Highest Rated':
        filtered.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case 'Lowest Rated':
        filtered.sort((a, b) => a.rating.compareTo(b.rating));
        break;
    }

    return filtered;
  }

  double get _averageRating {
    final reviews = _reviews;
    if (reviews.isEmpty) return 0.0;
    final sum = reviews.fold<double>(0.0, (sum, review) => sum + review.rating);
    return sum / reviews.length;
  }

  bool get _hasActiveFilter => _selectedRatingFilter != null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: Column(
        children: [
          // Header
          Container(
            color: Colors.white,
            padding: const EdgeInsets.only(top: 8),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    // Back arrow icon
                    const IOSBackButton(),
                    const Expanded(
                      child: Text(
                        'Patient Reviews',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1C1C1E),
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    // Invisible spacer to center the title
                    const SizedBox(width: 40),
                  ],
                ),
              ),
            ),
          ),

          // Main Content
          Expanded(
            child: _isLoading
                ? const Center(child: CupertinoActivityIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _errorMessage!,
                              style: const TextStyle(color: Color(0xFFB00020)),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            CupertinoButton(
                              onPressed: _loadReviews,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Overall Average Rating Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Overall Average Rating',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Color(0xFF6E6E73),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              _averageRating.toStringAsFixed(1),
                              style: const TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1C1C1E),
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(width: 16),
                            _StarRating(rating: _averageRating, starSize: 24),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _hasActiveFilter
                              ? 'Showing ${_reviews.length} of ${_allReviews.length} reviews'
                              : 'Based on ${_reviews.length} reviews',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF6E6E73),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Sort and Filter Section
                  Row(
                    children: [
                      // Sort by dropdown
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                _showSortDialog();
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Sort by: $_selectedSort',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF1C1C1E),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const Icon(
                                      CupertinoIcons.chevron_down,
                                      size: 16,
                                      color: Color(0xFF6E6E73),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Filter button
                      Container(
                        decoration: BoxDecoration(
                          color: _hasActiveFilter
                              ? const Color(0xFF6AB4F7).withValues(alpha: 0.1)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: _hasActiveFilter
                              ? Border.all(
                                  color: const Color(0xFF6AB4F7),
                                  width: 1,
                                )
                              : null,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              _showFilterDialog();
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    CupertinoIcons.slider_horizontal_3,
                                    size: 18,
                                    color: _hasActiveFilter
                                        ? const Color(0xFF6AB4F7)
                                        : const Color(0xFF1C1C1E),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _hasActiveFilter
                                        ? '$_selectedRatingFilter★'
                                        : 'Filter',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: _hasActiveFilter
                                          ? const Color(0xFF6AB4F7)
                                          : const Color(0xFF1C1C1E),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Review List
                  if (_reviews.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(40),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Icon(
                            CupertinoIcons.star,
                            size: 48,
                            color: CupertinoColors.systemGrey.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No reviews yet',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Reviews from your patients will appear here.\nPatients can leave reviews from their profile page.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: CupertinoColors.systemGrey,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._reviews.map(
                      (review) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _ReviewCard(review: review),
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

  void _showSortDialog() {
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedSort = 'Most Recent';
              });
              Navigator.pop(context);
            },
            isDefaultAction: _selectedSort == 'Most Recent',
            child: const Text('Most Recent'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedSort = 'Highest Rated';
              });
              Navigator.pop(context);
            },
            isDefaultAction: _selectedSort == 'Highest Rated',
            child: const Text('Highest Rated'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedSort = 'Lowest Rated';
              });
              Navigator.pop(context);
            },
            isDefaultAction: _selectedSort == 'Lowest Rated',
            child: const Text('Lowest Rated'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
      ),
    );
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
            color: Color(0xFF8E8E93),
          ),
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedRatingFilter = null; // All reviews
              });
              Navigator.pop(context);
            },
            isDefaultAction: _selectedRatingFilter == null,
            child: const Text('All Reviews'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedRatingFilter = 5;
              });
              Navigator.pop(context);
            },
            isDefaultAction: _selectedRatingFilter == 5,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...List.generate(
                  5,
                  (index) => const Icon(
                    CupertinoIcons.star_fill,
                    size: 16,
                    color: Color(0xFFFFC107),
                  ),
                ),
                const SizedBox(width: 8),
                const Text('5 Stars'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedRatingFilter = 4;
              });
              Navigator.pop(context);
            },
            isDefaultAction: _selectedRatingFilter == 4,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...List.generate(
                  4,
                  (index) => const Icon(
                    CupertinoIcons.star_fill,
                    size: 16,
                    color: Color(0xFFFFC107),
                  ),
                ),
                const Icon(
                  CupertinoIcons.star,
                  size: 16,
                  color: Color(0xFFD1D1D6),
                ),
                const SizedBox(width: 8),
                const Text('4 Stars'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedRatingFilter = 3;
              });
              Navigator.pop(context);
            },
            isDefaultAction: _selectedRatingFilter == 3,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...List.generate(
                  3,
                  (index) => const Icon(
                    CupertinoIcons.star_fill,
                    size: 16,
                    color: Color(0xFFFFC107),
                  ),
                ),
                ...List.generate(
                  2,
                  (index) => const Icon(
                    CupertinoIcons.star,
                    size: 16,
                    color: Color(0xFFD1D1D6),
                  ),
                ),
                const SizedBox(width: 8),
                const Text('3 Stars'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedRatingFilter = 2;
              });
              Navigator.pop(context);
            },
            isDefaultAction: _selectedRatingFilter == 2,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...List.generate(
                  2,
                  (index) => const Icon(
                    CupertinoIcons.star_fill,
                    size: 16,
                    color: Color(0xFFFFC107),
                  ),
                ),
                ...List.generate(
                  3,
                  (index) => const Icon(
                    CupertinoIcons.star,
                    size: 16,
                    color: Color(0xFFD1D1D6),
                  ),
                ),
                const SizedBox(width: 8),
                const Text('2 Stars'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedRatingFilter = 1;
              });
              Navigator.pop(context);
            },
            isDefaultAction: _selectedRatingFilter == 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  CupertinoIcons.star_fill,
                  size: 16,
                  color: Color(0xFFFFC107),
                ),
                ...List.generate(
                  4,
                  (index) => const Icon(
                    CupertinoIcons.star,
                    size: 16,
                    color: Color(0xFFD1D1D6),
                  ),
                ),
                const SizedBox(width: 8),
                const Text('1 Star'),
              ],
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
      ),
    );
  }
}

class Review {
  final String reviewerName;
  final String date;
  final double rating;  // Changed from int to double
  final String reviewText;

  Review({
    required this.reviewerName,
    required this.date,
    required this.rating,
    required this.reviewText,
  });
}

class _ReviewCard extends StatelessWidget {
  final Review review;

  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.reviewerName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      review.date,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF8E8E93),
                      ),
                    ),
                  ],
                ),
              ),
              _StarRating(rating: review.rating.toDouble(), starSize: 16),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            review.reviewText,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF1C1C1E),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _StarRating extends StatelessWidget {
  final double rating;
  final double starSize;

  const _StarRating({required this.rating, this.starSize = 16});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final starIndex = index + 1;
        if (starIndex <= rating.floor()) {
          // Full star
          return Icon(
            CupertinoIcons.star_fill,
            size: starSize,
            color: const Color(0xFFFFC107),
          );
        } else if (starIndex - 1 < rating && rating < starIndex) {
          // Half star - use a Stack to create half fill effect
          return SizedBox(
            width: starSize,
            height: starSize,
            child: Stack(
              children: [
                Icon(
                  CupertinoIcons.star,
                  size: starSize,
                  color: const Color(0xFFD1D1D6),
                ),
                ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.5,
                    child: Icon(
                      CupertinoIcons.star_fill,
                      size: starSize,
                      color: const Color(0xFFFFC107),
                    ),
                  ),
                ),
              ],
            ),
          );
        } else {
          // Empty star
          return Icon(
            CupertinoIcons.star,
            size: starSize,
            color: const Color(0xFFD1D1D6),
          );
        }
      }),
    );
  }
}
