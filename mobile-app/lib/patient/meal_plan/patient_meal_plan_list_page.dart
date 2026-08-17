import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../config/api.dart';
import '../../services/api_service.dart';
import 'patient_meal_plan_detail_page_vertical.dart';
import 'patient_nutritionist_profile.dart';
import '../setting/select_nutritionist_page.dart';

class PatientMealPlanListPage extends StatefulWidget {
  final int? patientId;

  const PatientMealPlanListPage({super.key, this.patientId});

  @override
  State<PatientMealPlanListPage> createState() =>
      _PatientMealPlanListPageState();
}

class _PatientMealPlanListPageState extends State<PatientMealPlanListPage> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _templates = [];
  String? _error;

  // Nutritionist data
  Map<String, dynamic>? _nutritionist;
  bool _isLoadingNutritionist = true;

  // Request status: 'approved', 'pending', or null
  String? _requestStatus;

  // Rejection data
  bool _hasRejection = false;
  String? _rejectionReason;
  String? _rejectionNutritionistName;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([_loadNutritionist(), _loadTemplates()]);
  }

  Future<void> _loadNutritionist() async {
    if (widget.patientId == null) return;

    setState(() => _isLoadingNutritionist = true);

    try {
      // Load selected nutritionist and request status
      final response = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/patients/${widget.patientId}/selected-nutritionist',
        ),
        headers: ApiService.noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _nutritionist = data['selectedNutritionist'];
            _requestStatus = data['requestStatus'];
            _isLoadingNutritionist = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _nutritionist = null;
            _requestStatus = null;
            _isLoadingNutritionist = false;
          });
        }
      }

      // If no approved nutritionist, check for rejection
      if (_requestStatus != 'approved') {
        await _loadRejectionInfo();
      } else {
        // Clear rejection if approved
        if (mounted) {
          setState(() {
            _hasRejection = false;
            _rejectionReason = null;
            _rejectionNutritionistName = null;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _nutritionist = null;
          _requestStatus = null;
          _isLoadingNutritionist = false;
        });
      }
    }
  }

  Future<void> _loadRejectionInfo() async {
    if (widget.patientId == null) return;

    try {
      final response = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/patients/${widget.patientId}/nutritionist-rejection',
        ),
        headers: ApiService.noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _hasRejection = data['hasRejection'] ?? false;
            _rejectionReason = data['rejectionReason'];
            _rejectionNutritionistName = data['nutritionistName'];
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading rejection info: $e');
    }
  }

  void _openSelectNutritionistPage() {
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (context) =>
            SelectNutritionistPage(patientId: widget.patientId!),
      ),
    ).then((_) {
      // Reload data when returning from selection page
      _loadData();
    });
  }

  void _dismissRejection() {
    setState(() {
      _hasRejection = false;
      _rejectionReason = null;
      _rejectionNutritionistName = null;
    });
  }

  Future<void> _loadTemplates() async {
    if (widget.patientId == null) {
      setState(() {
        _isLoading = false;
        _error = 'Please sign in to view meal plans';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/patients/${widget.patientId}/meal-plan-templates',
        ),
        headers: ApiService.noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);

        // Load completion data for each template
        final templatesWithProgress = await Future.wait(
          data.map((template) async {
            final templateMap = Map<String, dynamic>.from(template);

            try {
              final summaryResponse = await http.get(
                Uri.parse(
                  '${ApiConfig.baseUrl}/api/patients/${widget.patientId}/meal-completion/${template['id']}/summary?week_number=1',
                ),
                headers: ApiService.noCacheHeaders,
              );

              if (summaryResponse.statusCode == 200) {
                templateMap['progress'] = json.decode(summaryResponse.body);
              }
            } catch (e) {
              debugPrint('Error loading progress: $e');
            }

            return templateMap;
          }),
        );

        if (mounted) {
          setState(() {
            _templates = templatesWithProgress;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _error = 'Failed to load meal plans';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Error: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _refreshData() async {
    await _loadData();
  }

  void _openTemplateDetails(Map<String, dynamic> template) {
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (context) => PatientMealPlanDetailPageVertical(
          patientId: widget.patientId!,
          template: template,
        ),
      ),
    ).then((_) => _loadData());
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: CupertinoColors.systemBackground,
        border: null,
        middle: const Text(
          'Meal Plans',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
          ),
        ),
        // No back button!
        automaticallyImplyLeading: false,
      ),
      child: SafeArea(
        child: _isLoading && _isLoadingNutritionist
            ? const Center(child: CupertinoActivityIndicator())
            : _error != null
            ? _buildErrorState()
            : RefreshIndicator(
                onRefresh: _refreshData,
                child: CustomScrollView(
                  slivers: [
                    // Show rejection message only if rejected AND no pending/approved request
                    if (_hasRejection && _requestStatus == null)
                      SliverToBoxAdapter(child: _buildRejectionCard()),

                    // Show appropriate state based on request status
                    if (_requestStatus == null && !_hasRejection)
                      // No nutritionist selected - show Select button
                      SliverToBoxAdapter(child: _buildSelectNutritionistCard())
                    else if (_requestStatus == 'pending')
                      // Pending request - show pending status
                      SliverToBoxAdapter(child: _buildPendingRequestCard())
                    else if (_requestStatus == 'approved' &&
                        _nutritionist != null)
                      // Approved - show nutritionist card
                      SliverToBoxAdapter(child: _buildNutritionistCard()),

                    // Meal Plan Templates (only show if approved)
                    if (_requestStatus == 'approved' && _templates.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 16,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.doc_text,
                                  size: 56,
                                  color: CupertinoColors.systemGrey.withValues(
                                    alpha: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No meal plans yet',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: CupertinoColors.secondaryLabel,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Your nutritionist will assign meal plans soon',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: CupertinoColors.tertiaryLabel,
                                    letterSpacing: -0.2,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (_requestStatus == 'approved' &&
                        _templates.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) =>
                                _buildMealPlanCard(_templates[index]),
                            childCount: _templates.length,
                          ),
                        ),
                      )
                    else if (_requestStatus != 'approved')
                      // Show empty state for non-approved users
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 16,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.person_2,
                                  size: 56,
                                  color: CupertinoColors.systemGrey.withValues(
                                    alpha: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _requestStatus == 'pending'
                                      ? 'Waiting for approval'
                                      : 'Get started with a nutritionist',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: CupertinoColors.secondaryLabel,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _requestStatus == 'pending'
                                      ? 'Once approved, your meal plans will appear here'
                                      : 'Select a nutritionist to get personalized meal plans',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: CupertinoColors.tertiaryLabel,
                                    letterSpacing: -0.2,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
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
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            CupertinoIcons.exclamationmark_triangle,
            size: 64,
            color: CupertinoColors.systemRed.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 16),
          Text(
            _error!,
            style: const TextStyle(
              fontSize: 17,
              color: CupertinoColors.secondaryLabel,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 24),
          CupertinoButton.filled(
            onPressed: _loadData,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  // Card shown when patient has no nutritionist selected
  Widget _buildSelectNutritionistCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF007AFF).withOpacity(0.1),
              const Color(0xFF5856D6).withOpacity(0.1),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFF007AFF).withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF007AFF).withOpacity(0.15),
              ),
              child: const Icon(
                CupertinoIcons.person_badge_plus,
                color: Color(0xFF007AFF),
                size: 36,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Find Your Nutritionist',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.label,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Get personalized meal plans and expert guidance from a qualified nutritionist',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: CupertinoColors.secondaryLabel,
                height: 1.4,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: CupertinoButton(
                color: const Color(0xFF007AFF),
                borderRadius: BorderRadius.circular(14),
                onPressed: _openSelectNutritionistPage,
                child: const Text(
                  'Select Nutritionist',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: CupertinoColors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Card shown when patient has pending request
  Widget _buildPendingRequestCard() {
    final nutritionistName = _nutritionist?['name'] ?? 'Nutritionist';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF9E6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFFFE066), width: 1.5),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFF9500).withOpacity(0.15),
                  ),
                  child: const Icon(
                    CupertinoIcons.clock_fill,
                    color: Color(0xFFFF9500),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Pending Request',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1C1C1E),
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Waiting for $nutritionistName to respond',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF8E8E93),
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.info_circle,
                    color: Color(0xFFFF9500),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'You\'ll be notified once the nutritionist responds to your request.',
                      style: TextStyle(
                        fontSize: 14,
                        color: const Color(0xFF1C1C1E).withOpacity(0.8),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Card shown when patient's request was rejected
  Widget _buildRejectionCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0F0),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFFFF3B30).withOpacity(0.3),
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFF3B30).withOpacity(0.15),
                  ),
                  child: const Icon(
                    CupertinoIcons.xmark_circle_fill,
                    color: Color(0xFFFF3B30),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Request Declined',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1C1C1E),
                          letterSpacing: -0.4,
                        ),
                      ),
                      if (_rejectionNutritionistName != null)
                        Text(
                          'by $_rejectionNutritionistName',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF8E8E93),
                          ),
                        ),
                    ],
                  ),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(32, 32),
                  onPressed: _dismissRejection,
                  child: const Icon(
                    CupertinoIcons.xmark,
                    color: Color(0xFF8E8E93),
                    size: 20,
                  ),
                ),
              ],
            ),
            if (_rejectionReason != null && _rejectionReason!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFE5E5EA),
                    width: 0.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Reason',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF8E8E93),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _rejectionReason!,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFF1C1C1E),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: CupertinoButton(
                color: const Color(0xFF007AFF),
                borderRadius: BorderRadius.circular(12),
                padding: const EdgeInsets.symmetric(vertical: 14),
                onPressed: _openSelectNutritionistPage,
                child: const Text(
                  'Find Another Nutritionist',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: CupertinoColors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openNutritionistProfile() {
    if (_nutritionist == null) return;

    final nutritionistId = _nutritionist!['id'];
    final name = _nutritionist!['name'] ?? 'Nutritionist';
    final qualification =
        _nutritionist!['qualification'] ?? 'Registered Nutritionist';
    final profileImage = _nutritionist!['profile_image'];
    final rating = (_nutritionist!['rating'] ?? 0).toDouble();
    final totalReviews = _nutritionist!['total_reviews'] ?? 0;

    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (context) => PatientNutritionistProfilePage(
          patientId: widget.patientId!,
          nutritionistId: nutritionistId,
          name: name,
          headline: qualification,
          profileImage: profileImage,
          rating: rating,
          totalReviews: totalReviews,
        ),
      ),
    );
  }

  Widget _buildNutritionistCard() {
    final name = _nutritionist!['name'] ?? 'Nutritionist';
    final qualification =
        _nutritionist!['qualification'] ?? 'Registered Nutritionist';
    final note = _nutritionist!['latest_note'];
    final noteDate = _nutritionist!['latest_note_date'];
    final profileImage = _nutritionist!['profile_image'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: GestureDetector(
        onTap: _openNutritionistProfile,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: CupertinoColors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  // Profile Picture
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF007AFF).withOpacity(0.1),
                    ),
                    child:
                        profileImage != null &&
                            profileImage.toString().isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              profileImage.toString().startsWith('http')
                                  ? profileImage
                                  : '${ApiConfig.baseUrl}$profileImage',
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                CupertinoIcons.person_fill,
                                color: Color(0xFF007AFF),
                                size: 28,
                              ),
                              loadingBuilder:
                                  (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return const Center(
                                      child: CupertinoActivityIndicator(),
                                    );
                                  },
                            ),
                          )
                        : const Icon(
                            CupertinoIcons.person_fill,
                            color: Color(0xFF007AFF),
                            size: 28,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: CupertinoColors.label,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          qualification,
                          style: const TextStyle(
                            fontSize: 14,
                            color: CupertinoColors.secondaryLabel,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Chevron indicator for tap action
                  const Icon(
                    CupertinoIcons.chevron_right,
                    size: 20,
                    color: CupertinoColors.systemGrey,
                  ),
                ],
              ),

              if (note != null && note.toString().isNotEmpty) ...[
                const SizedBox(height: 20),
                const Text(
                  'Note from your Nutritionist',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: CupertinoColors.label,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F6FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE0EAFF),
                      width: 0.8,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        note,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: CupertinoColors.label,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (noteDate != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          _formatDate(noteDate),
                          style: const TextStyle(
                            fontSize: 13,
                            color: CupertinoColors.secondaryLabel,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMealPlanCard(Map<String, dynamic> template) {
    final name = template['name'] ?? 'Meal Plan';
    final description = template['description'] ?? '';
    final durationDays = template['duration_days'] ?? 7;
    final nutritionistNote = template['nutritionist_note'];
    final progress = template['progress'];
    final completionPercentage = progress?['completion_percentage'] ?? 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: () => _openTemplateDetails(template),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: CupertinoColors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.label,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  Icon(
                    CupertinoIcons.chevron_forward,
                    size: 20,
                    color: CupertinoColors.systemGrey.withValues(alpha: 0.6),
                  ),
                ],
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 15,
                    color: CupertinoColors.secondaryLabel,
                    height: 1.4,
                    letterSpacing: -0.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],

              // Nutritionist Note
              if (nutritionistNote != null &&
                  nutritionistNote.toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFFFE082),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        CupertinoIcons.chat_bubble_text_fill,
                        size: 16,
                        color: Color(0xFFFFA726),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          nutritionistNote.toString(),
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: CupertinoColors.label,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 27,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Progress Bar
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Progress',
                        style: TextStyle(
                          fontSize: 13,
                          color: CupertinoColors.secondaryLabel,
                        ),
                      ),
                      Text(
                        '$completionPercentage%',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF007AFF),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: completionPercentage / 100,
                      backgroundColor: CupertinoColors.systemGrey6,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF007AFF),
                      ),
                      minHeight: 8,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Duration
              _buildStat(
                icon: CupertinoIcons.calendar,
                label: '$durationDays Days Plan',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStat({
    required IconData icon,
    required String label,
    Color? iconColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: iconColor ?? CupertinoColors.systemGrey),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: CupertinoColors.secondaryLabel,
              letterSpacing: -0.2,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final diff = now.difference(date);

      if (diff.inDays == 0) {
        return 'Today';
      } else if (diff.inDays == 1) {
        return 'Yesterday';
      } else if (diff.inDays < 7) {
        return '${diff.inDays} days ago';
      } else {
        return '${date.day}/${date.month}/${date.year}';
      }
    } catch (e) {
      return dateStr;
    }
  }
}
