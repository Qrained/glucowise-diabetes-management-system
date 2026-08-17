import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'dart:convert';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'package:glucosewise_new/patient/patient_message_thread_page.dart';

class NutritionistFeedback {
  final String id;
  final String author;
  final String message;
  final DateTime date;
  final DateTime? updatedAt;
  final double rating;
  final bool isMine;

  const NutritionistFeedback({
    required this.id,
    required this.author,
    required this.message,
    required this.date,
    required this.rating,
    this.updatedAt,
    this.isMine = false,
  });

  bool get wasEdited => updatedAt != null;

  NutritionistFeedback copyWith({
    String? message,
    DateTime? date,
    DateTime? updatedAt,
    double? rating,
  }) {
    return NutritionistFeedback(
      id: id,
      author: author,
      message: message ?? this.message,
      date: date ?? this.date,
      updatedAt: updatedAt ?? this.updatedAt,
      rating: rating ?? this.rating,
      isMine: isMine,
    );
  }
}

class NutritionistNote {
  final String id;
  final String message;
  final DateTime date;

  const NutritionistNote({
    required this.id,
    required this.message,
    required this.date,
  });
}

class SharedEducationalResource {
  final String id;
  final String title;
  final String description;
  final String? imageUrl;
  final DateTime date;
  final String category; // Diet, Monitoring, Lifestyle, Medical, Cultural

  const SharedEducationalResource({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.date,
    required this.category,
  });
}

class SharedExercise {
  final String id;
  final String title;
  final String description;
  final String? descriptionDelta;
  final String? imageUrl;
  final String? videoUrl;
  final String? setsReps;
  final DateTime date;
  final String category; // Upper Body, Lower Body, Core, Cardio, Flexibility, Balance, Full Body

  const SharedExercise({
    required this.id,
    required this.title,
    required this.description,
    this.descriptionDelta,
    this.imageUrl,
    this.videoUrl,
    this.setsReps,
    required this.date,
    required this.category,
  });
}

class PatientNutritionistProfilePage extends StatefulWidget {
  final int patientId;
  final int nutritionistId;
  final String name;
  final String headline;
  final String? profileImage;
  final double rating;
  final int totalReviews;

  const PatientNutritionistProfilePage({
    super.key,
    required this.patientId,
    required this.nutritionistId,
    required this.name,
    required this.headline,
    this.profileImage,
    required this.rating,
    required this.totalReviews,
  });

  @override
  State<PatientNutritionistProfilePage> createState() =>
      _PatientNutritionistProfilePageState();
}

class _PatientNutritionistProfilePageState
    extends State<PatientNutritionistProfilePage> {
  List<NutritionistNote> _nutritionistNotes = [];
  List<NutritionistFeedback> _patientFeedback = [];
  List<SharedEducationalResource> _educationalResources = [];
  List<SharedExercise> _exercises = [];
  bool _isLoadingNotes = true;
  bool _isLoadingFeedback = true;
  bool _isLoadingResources = true;
  bool _isLoadingExercises = true;
  String? _notesError;
  String? _feedbackError;
  String? _resourcesError;
  String? _exercisesError;

  // Current rating and review count (updated dynamically)
  late double _currentRating;
  late int _currentTotalReviews;

  // Filter state: 'notes', 'feedback', 'educational', 'exercises' - single selection
  String? _selectedFilter = 'notes'; // Default to showing notes

  // Category filters for educational resources
  final Set<String> _selectedResourceCategories =
      {}; // Diet, Monitoring, Lifestyle, Medical, Cultural

  // Category filters for exercises
  final Set<String> _selectedExerciseCategories =
      {}; // Upper Body, Lower Body, Core, Cardio, Flexibility, Balance, Full Body

  @override
  void initState() {
    super.initState();
    _currentRating = widget.rating;
    _currentTotalReviews = widget.totalReviews;
    _loadNutritionistNotes();
    _loadPatientFeedback();
    _loadEducationalResources();
    _loadExercises();
    _loadNutritionistStats();
  }

  Future<void> _loadNutritionistStats() async {
    try {
      final stats = await ApiService.getNutritionistStats(widget.nutritionistId);
      if (!mounted) return;
      setState(() {
        _currentRating = (stats['average_rating'] as num?)?.toDouble() ?? widget.rating;
        _currentTotalReviews = (stats['total_reviews'] as int?) ?? widget.totalReviews;
      });
    } catch (e) {
      debugPrint('Error loading nutritionist stats: $e');
      // Keep existing values if fetch fails
    }
  }

  Future<void> _refreshData() async {
    await Future.wait([
      _loadNutritionistNotes(),
      _loadPatientFeedback(),
      _loadEducationalResources(),
      _loadExercises(),
      _loadNutritionistStats(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F7),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 56,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Nutritionist Profile',
          style: TextStyle(
            fontFamily: '.SF Pro Display',
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: Color(0xFF1C1C1E),
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () {
                Navigator.push(
                  context,
                  SwipeablePageRoute.create(
                    builder: (_) => PatientMessageThreadPage(
                      patientId: widget.patientId,
                      nutritionistId: widget.nutritionistId,
                      nutritionistName: widget.name,
                      nutritionistProfileImage: widget.profileImage,
                    ),
                  ),
                );
              },
              child: const Icon(
                CupertinoIcons.chat_bubble_2_fill,
                color: Color(0xFF007AFF), // iOS blue
                size: 24,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Content
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshData,
                color: const Color(0xFF007AFF),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildProfileHeader(context),
                      const SizedBox(height: 20),
                      // Filter Chips (below profile card)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _FilterChip(
                                label: 'Notes from Your Nutritionist',
                                isSelected: _selectedFilter == 'notes',
                                onTap: () {
                                  setState(() {
                                    _selectedFilter = 'notes';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _FilterChip(
                                label: 'Your Feedback',
                                isSelected: _selectedFilter == 'feedback',
                                onTap: () {
                                  setState(() {
                                    _selectedFilter = 'feedback';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _FilterChip(
                                label: 'Educational Resources',
                                isSelected: _selectedFilter == 'educational',
                                onTap: () {
                                  setState(() {
                                    _selectedFilter = 'educational';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _FilterChip(
                                label: 'Exercises',
                                isSelected: _selectedFilter == 'exercises',
                                onTap: () {
                                  setState(() {
                                    _selectedFilter = 'exercises';
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Show selected content section
                      if (_selectedFilter == 'notes') ...[
                        _buildNotesCard(),
                      ] else if (_selectedFilter == 'feedback') ...[
                        _buildFeedbackCard(),
                      ] else if (_selectedFilter == 'educational') ...[
                        _buildEducationalResourcesCard(),
                      ] else if (_selectedFilter == 'exercises') ...[
                        _buildExercisesCard(),
                      ],
                      const SizedBox(height: 28),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context) {
    return Container(
      width: double.infinity,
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
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFE9EFF5),
            ),
            child: ClipOval(
              child:
                  widget.profileImage != null && widget.profileImage!.isNotEmpty
                  ? Image.network(
                      widget.profileImage!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        CupertinoIcons.person_crop_circle_fill,
                        size: 48,
                        color: Color(0xFF8E8E93),
                      ),
                    )
                  : const Icon(
                      CupertinoIcons.person_crop_circle_fill,
                      size: 48,
                      color: Color(0xFF8E8E93),
                    ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.name,
                  style: const TextStyle(
                    fontFamily: '.SF Pro Display',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.headline,
                  style: const TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF6E6E73),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _currentRating.toStringAsFixed(1),
                  style: const TextStyle(
                    fontFamily: '.SF Pro Display',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 6),
                Row(children: _buildRatingStars(_currentRating)),
                const SizedBox(height: 6),
                Text(
                  '$_currentTotalReviews reviews',
                  style: const TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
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

  Future<void> _loadNutritionistNotes() async {
    setState(() {
      _isLoadingNotes = true;
      _notesError = null;
    });
    try {
      final rawNotes = await ApiService.getPatientNutritionistNotes(
        widget.patientId,
        widget.nutritionistId,
      );
      final notes = rawNotes
          .map((e) => _mapNote(Map<String, dynamic>.from(e)))
          .toList();
      if (!mounted) return;
      setState(() {
        _nutritionistNotes = notes;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _notesError = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingNotes = false;
        });
      }
    }
  }

  Future<void> _loadPatientFeedback() async {
    setState(() {
      _isLoadingFeedback = true;
      _feedbackError = null;
    });
    try {
      final raw = await ApiService.getPatientNutritionistFeedback(
        widget.patientId,
        widget.nutritionistId,
      );
      if (!mounted) return;
      setState(() {
        _patientFeedback = raw == null
            ? []
            : [_mapFeedback(Map<String, dynamic>.from(raw))];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedbackError = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingFeedback = false;
        });
      }
    }
  }

  Future<void> _loadEducationalResources() async {
    setState(() {
      _isLoadingResources = true;
      _resourcesError = null;
    });
    try {
      final messages = await ApiService.getPatientConversationMessages(
        patientId: widget.patientId,
        nutritionistId: widget.nutritionistId,
      );

      // Filter messages from nutritionist that contain educational content
      // Educational resources are identified by emoji prefixes (📚, 💡) or specific patterns
      final resources = <SharedEducationalResource>[];

      for (final msg in messages) {
        final senderRole = msg['sender_role']?.toString() ?? '';
        if (senderRole != 'nutritionist') continue;

        String messageText = msg['message_text']?.toString() ?? '';
        final attachmentUrl = msg['attachment_url']?.toString();
        final createdAt = _parseDate(msg['created_at']) ?? DateTime.now();

        // Check if message contains educational content indicators
        if (messageText.startsWith('📚') ||
            messageText.startsWith('💡') ||
            messageText.startsWith('📄') ||
            (attachmentUrl != null &&
                attachmentUrl.isNotEmpty &&
                messageText.isNotEmpty)) {
          // Extract title and description from message
          String title = '';
          String description = '';
          String? imageUrl = attachmentUrl;

          // Extract image URL from message text if present (format: [View image: URL])
          // This pattern matches [View image: URL] even if URL spans multiple lines
          final imagePattern = RegExp(
            r'\[View image:\s*([^\]]+)\]',
            dotAll: true,
          );
          final imageMatch = imagePattern.firstMatch(messageText);
          if (imageMatch != null) {
            String? extractedUrl = imageMatch.group(1)?.trim();
            if (extractedUrl != null && extractedUrl.isNotEmpty) {
              imageUrl = extractedUrl;
              // Remove the image reference from message text before processing
              messageText = messageText.replaceAll(imagePattern, '').trim();
            }
          }

          if (messageText.startsWith('📚') ||
              messageText.startsWith('💡') ||
              messageText.startsWith('📄')) {
            final lines = messageText.split('\n');
            if (lines.isNotEmpty) {
              // Remove emoji from first line to get title
              title = lines[0].replaceAll(RegExp(r'[📚💡📄]'), '').trim();
              if (lines.length > 1) {
                description = lines.sublist(1).join('\n').trim();
              }
            }
          } else {
            final lines = messageText.split('\n');
            title = lines.isNotEmpty ? lines[0].trim() : '';
            if (lines.length > 1) {
              description = lines.sublist(1).join('\n').trim();
            } else {
              description = messageText;
            }
          }

          // Clean up description - remove any remaining image references and extra whitespace
          description = description
              .replaceAll(RegExp(r'\[View image:.*?\]', dotAll: true), '')
              .replaceAll(RegExp(r'\n\n+'), '\n\n') // Remove excessive newlines
              .trim();

          // Infer category from title and description
          final category = _inferCategory(title, description);

          if (title.isNotEmpty) {
            resources.add(
              SharedEducationalResource(
                id: msg['id']?.toString() ?? '',
                title: title,
                description: description,
                imageUrl: imageUrl,
                date: createdAt,
                category: category,
              ),
            );
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _educationalResources = resources;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resourcesError = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingResources = false;
        });
      }
    }
  }

  Future<void> _loadExercises() async {
    setState(() {
      _isLoadingExercises = true;
      _exercisesError = null;
    });
    try {
      final messages = await ApiService.getPatientConversationMessages(
        patientId: widget.patientId,
        nutritionistId: widget.nutritionistId,
      );

      final exercises = <SharedExercise>[];

      for (final msg in messages) {
        final senderRole = msg['sender_role']?.toString() ?? '';
        if (senderRole != 'nutritionist') continue;

        String messageText = msg['message_text']?.toString() ?? '';
        final attachmentUrl = msg['attachment_url']?.toString();
        final descriptionDelta = msg['description_delta']?.toString();
        final createdAt = _parseDate(msg['created_at']) ?? DateTime.now();

        // Check if message is an exercise (starts with 💪)
        if (messageText.startsWith('💪') || messageText.contains('Exercise:')) {
          String title = '';
          String description = '';
          String? imageUrl = attachmentUrl;
          String? videoUrl;
          String? setsReps;

          // Extract image URL from message text if present
          final imagePattern = RegExp(
            r'\[View image:\s*([^\]]+)\]',
            dotAll: true,
          );
          final imageMatch = imagePattern.firstMatch(messageText);
          if (imageMatch != null) {
            String? extractedUrl = imageMatch.group(1)?.trim();
            if (extractedUrl != null && extractedUrl.isNotEmpty) {
              imageUrl = extractedUrl;
              messageText = messageText.replaceAll(imagePattern, '').trim();
            }
          }

          // Extract video URL
          final videoPattern = RegExp(r'Video:\s*(https?://[^\s\n]+)');
          final videoMatch = videoPattern.firstMatch(messageText);
          if (videoMatch != null) {
            videoUrl = videoMatch.group(1)?.trim();
            messageText = messageText.replaceAll(videoMatch.group(0)!, '').trim();
          }

          // Extract sets/reps
          final setsRepsPattern = RegExp(r'Sets/Reps:\s*([^\n]+)');
          final setsRepsMatch = setsRepsPattern.firstMatch(messageText);
          if (setsRepsMatch != null) {
            setsReps = setsRepsMatch.group(1)?.trim();
            messageText = messageText.replaceAll(setsRepsMatch.group(0)!, '').trim();
          }

          // Parse title and description
          final lines = messageText.split('\n');
          if (lines.isNotEmpty) {
            // Remove emoji and "Exercise:" prefix from first line
            title = lines[0]
                .replaceAll(RegExp(r'^💪\s*'), '')
                .replaceAll(RegExp(r'^Exercise:\s*'), '')
                .trim();
            if (lines.length > 1) {
              description = lines.sublist(1).join('\n').trim();
            }
          }

          // Clean up description
          description = description
              .replaceAll(RegExp(r'\n\n+'), '\n\n')
              .trim();

          // Infer exercise category
          final category = _inferExerciseCategory(title, description);

          if (title.isNotEmpty) {
            exercises.add(
              SharedExercise(
                id: msg['id']?.toString() ?? '',
                title: title,
                description: description,
                descriptionDelta: descriptionDelta,
                imageUrl: imageUrl,
                videoUrl: videoUrl,
                setsReps: setsReps,
                date: createdAt,
                category: category,
              ),
            );
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _exercises = exercises;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _exercisesError = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingExercises = false;
        });
      }
    }
  }

  String _inferExerciseCategory(String title, String description) {
    final combinedText = '${title.toLowerCase()} ${description.toLowerCase()}';

    // Cardio keywords - CHECK FIRST (more specific phrases like "fat loss" and "shred")
    if (combinedText.contains(
      RegExp(
        r'\b(cardio|fat loss|fat burn|shred|hiit|run|jog|walk|cycling|bike|swim|aerobic|heart rate|endurance|treadmill|elliptical|calorie burn|metabolism)\b',
      ),
    )) {
      return 'Cardio';
    }

    // Full Body keywords - CHECK EARLY (since "full body" + "lower body" might both exist)
    if (combinedText.contains(
      RegExp(
        r'\bfull.?body\b',
      ),
    )) {
      return 'Full Body';
    }

    // Upper Body keywords
    if (combinedText.contains(
      RegExp(
        r'\b(arm|shoulder|chest|push.?up|pull.?up|bicep|tricep|upper body|dumbbell press|bench press|overhead|lat)\b',
      ),
    )) {
      return 'Upper Body';
    }

    // Lower Body keywords
    if (combinedText.contains(
      RegExp(
        r'\b(leg|squat|lunge|calf|thigh|glute|lower body|hip|knee|hamstring|quadricep)\b',
      ),
    )) {
      return 'Lower Body';
    }

    // Core keywords
    if (combinedText.contains(
      RegExp(
        r'\b(core|ab|abdominal|plank|crunch|sit.?up|oblique|belly|torso)\b',
      ),
    )) {
      return 'Core';
    }

    // Flexibility keywords
    if (combinedText.contains(
      RegExp(
        r'\b(stretch|flexibility|yoga|pilates|mobility|range of motion|hamstring stretch|quad stretch)\b',
      ),
    )) {
      return 'Flexibility';
    }

    // Balance keywords
    if (combinedText.contains(
      RegExp(
        r'\b(balance|stability|coordination|single leg|standing|equilibrium)\b',
      ),
    )) {
      return 'Balance';
    }

    // Default to Full Body
    return 'Full Body';
  }

  NutritionistNote _mapNote(Map<String, dynamic> data) {
    final rawDate = data['created_at'];
    final parsedDate = _parseDate(rawDate) ?? DateTime.now();
    return NutritionistNote(
      id: data['id']?.toString() ?? '${parsedDate.microsecondsSinceEpoch}',
      message: (data['note_text'] ?? '').toString(),
      date: parsedDate,
    );
  }

  NutritionistFeedback _mapFeedback(Map<String, dynamic> data) {
    final createdAt = _parseDate(data['created_at']) ?? DateTime.now();
    return NutritionistFeedback(
      id: data['id']?.toString() ?? '${createdAt.microsecondsSinceEpoch}',
      author: (data['patient_name'] as String?) ?? 'You',
      message: (data['review_text'] ?? '').toString(),
      date: createdAt,
      updatedAt: _parseDate(data['updated_at']),
      rating: (data['rating'] as num?)?.toDouble() ?? 0,
      isMine: true,
    );
  }

  DateTime? _parseDate(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw);
    }
    return null;
  }

  String _inferCategory(String title, String description) {
    final combinedText = '${title.toLowerCase()} ${description.toLowerCase()}';

    // Cultural keywords
    if (combinedText.contains(
      RegExp(
        r'\b(ramadan|hari raya|mamak|hawker|cultural|fasting during|iftar|suhoor)\b',
      ),
    )) {
      return 'Cultural';
    }

    // Diet keywords
    if (combinedText.contains(
      RegExp(
        r'\b(carb|carbohydrate|food|meal|eating|diet|nutrition|portion|snack|breakfast|lunch|dinner|fiber|protein|label reading|plate method|gi foods|glycemic)\b',
      ),
    )) {
      return 'Diet';
    }

    // Monitoring keywords
    if (combinedText.contains(
      RegExp(
        r'\b(monitor|tracking|glucose|blood sugar|hba1c|ketone|cgm|continuous glucose|cholesterol|sleep|blood pressure|measure|test|check|reading)\b',
      ),
    )) {
      return 'Monitoring';
    }

    // Medical keywords
    if (combinedText.contains(
      RegExp(
        r'\b(medical|complication|disease|condition|sick|illness|retinopathy|nephropathy|kidney|eye|blood pressure|insulin resistance|diabetic|ketoacidosis|hypoglycemia)\b',
      ),
    )) {
      return 'Medical';
    }

    // Lifestyle keywords
    if (combinedText.contains(
      RegExp(
        r'\b(lifestyle|exercise|stress|sleep|foot care|medication|adherence|routine|habit|daily|wellness|health)\b',
      ),
    )) {
      return 'Lifestyle';
    }

    // Default to Lifestyle if no match
    return 'Lifestyle';
  }

  Future<void> _saveFeedback({
    required double rating,
    required String message,
  }) async {
    try {
      final response = await ApiService.submitPatientFeedback(
        patientId: widget.patientId,
        nutritionistId: widget.nutritionistId,
        rating: rating,
        message: message,
      );

      if (!mounted) return;
      
      // Update local feedback state
      setState(() {
        _patientFeedback = [_mapFeedback(response)];
        _feedbackError = null;
      });

      // Show success snackbar (no dialog)
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Review submitted successfully!'),
            backgroundColor: Color(0xFF34C759),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      
      setState(() {
        _feedbackError = 'Failed to submit review: $e';
      });
      
      // Show error snackbar
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit review: $e'),
            backgroundColor: const Color(0xFFFF3B30),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      rethrow; // Re-throw so the button handler can catch it
    }
  }

  Widget _buildNotesCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Notes from your Nutritionist',
            style: TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1C1C1E),
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoadingNotes)
            const Center(child: CupertinoActivityIndicator())
          else if (_notesError != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _notesError!,
                  style: const TextStyle(color: Color(0xFFB00020)),
                ),
                const SizedBox(height: 12),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  onPressed: _loadNutritionistNotes,
                  child: const Text('Retry'),
                ),
              ],
            )
          else if (_nutritionistNotes.isEmpty)
            const Text(
              'No notes yet. Your nutritionist will leave guidance here.',
              style: TextStyle(
                fontFamily: '.SF Pro Text',
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: Color(0xFF6E6E73),
              ),
            )
          else
            Column(
              children: _nutritionistNotes
                  .map(
                    (note) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: _NutritionistNoteTile(note: note),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  void _openFeedbackSheet({NutritionistFeedback? existing}) {
    final controller = TextEditingController(text: existing?.message ?? '');
    double rating = existing?.rating ?? 4.5;
    String? submitError;
    bool isSaving = false;

    showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) {
            return StatefulBuilder(
              builder: (context, setModalState) {
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).viewInsets.bottom,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 30,
                          offset: Offset(0, -10),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Drag handle
                        Center(
                          child: Container(
                            margin: const EdgeInsets.only(top: 8, bottom: 20),
                            width: 40,
                            height: 3,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD1D1D6),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        // Title row
                        Stack(
                          children: [
                            Center(
                              child: Text(
                                existing == null
                                    ? 'Submit Feedback'
                                    : 'Edit Feedback',
                                style: const TextStyle(
                                  fontFamily: '.SF Pro Display',
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.3,
                                  color: Color(0xFF1C1C1E),
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Icon(
                                  CupertinoIcons.xmark,
                                  color: Color(0xFF8E8E93),
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        // Rating section
                        const Text(
                          'Rating',
                          style: TextStyle(
                            fontFamily: '.SF Pro Text',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                            color: Color(0xFF6E6E73),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F2F7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Star icons
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: List.generate(5, (index) {
                                  final starValue = index + 1.0;
                                  final isFullStar = rating >= starValue;
                                  final isHalfStar = !isFullStar &&
                                      rating >= starValue - 0.5;
                                  return Icon(
                                    isFullStar
                                        ? CupertinoIcons.star_fill
                                        : (isHalfStar
                                            ? CupertinoIcons.star_lefthalf_fill
                                            : CupertinoIcons.star),
                                    color: const Color(0xFFFFCC00),
                                    size: 24,
                                  );
                                }),
                              ),
                              const SizedBox(width: 12),
                              // Slider
                              Expanded(
                                child: CupertinoSlider(
                                  value: rating,
                                  min: 1,
                                  max: 5,
                                  divisions: 8,
                                  activeColor: const Color(0xFF007AFF),
                                  onChanged: (value) =>
                                      setModalState(() => rating = value),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Rating value
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF007AFF),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  rating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    fontFamily: '.SF Pro Text',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        // Feedback section
                        const Text(
                          'Your Feedback',
                          style: TextStyle(
                            fontFamily: '.SF Pro Text',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                            color: Color(0xFF6E6E73),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Material(
                          color: Colors.transparent,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF2F2F7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFE5E5EA),
                                width: 1,
                              ),
                            ),
                            child: TextField(
                              controller: controller,
                              maxLines: 6,
                              minLines: 4,
                              autocorrect: false,
                              enableSuggestions: false,
                              spellCheckConfiguration:
                                  SpellCheckConfiguration.disabled(),
                              keyboardType: TextInputType.multiline,
                              textCapitalization: TextCapitalization.sentences,
                              style: const TextStyle(
                                fontFamily: '.SF Pro Text',
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                                letterSpacing: -0.2,
                                height: 1.4,
                                color: Color(0xFF1C1C1E),
                              ),
                              decoration: InputDecoration.collapsed(
                                hintText:
                                    'Share your experience with this nutritionist...\n\nWhat did you like? How did they help you?',
                                hintStyle: const TextStyle(
                                  fontFamily: '.SF Pro Text',
                                  fontSize: 15,
                                  height: 1.4,
                                  color: Color(0xFF8E8E93),
                                ),
                              ).copyWith(
                                contentPadding: const EdgeInsets.all(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (submitError != null) ...[
                          Text(
                            submitError!,
                            style: const TextStyle(
                              fontFamily: '.SF Pro Text',
                              color: Color(0xFFB00020),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        // Submit button
                        Container(
                          width: double.infinity,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF007AFF), Color(0xFF0051D5)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF007AFF)
                                    .withValues(alpha: 0.3),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: CupertinoButton(
                            borderRadius: BorderRadius.circular(14),
                            padding: EdgeInsets.zero,
                            onPressed: isSaving
                                ? null
                                : () async {
                                    final text = controller.text.trim();
                                    if (text.isEmpty) return;

                                    setModalState(() {
                                      isSaving = true;
                                      submitError = null;
                                    });
                                    try {
                                      await _saveFeedback(
                                        rating: rating,
                                        message: text,
                                      );
                                      if (mounted) {
                                        Navigator.of(context).pop(); // Close the modal
                                        // Refresh all page content
                                        await _refreshData();
                                      }
                                    } catch (e) {
                                      setModalState(() {
                                        submitError = e.toString();
                                      });
                                    } finally {
                                      if (mounted) {
                                        setModalState(() {
                                          isSaving = false;
                                        });
                                      }
                                    }
                                  },
                            child: isSaving
                                ? const CupertinoActivityIndicator(
                                    color: Colors.white,
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        existing == null
                                            ? CupertinoIcons.paperplane_fill
                                            : CupertinoIcons.checkmark_circle_fill,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        existing == null
                                            ? 'Submit Review'
                                            : 'Update Review',
                                        style: const TextStyle(
                                          fontFamily: '.SF Pro Text',
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: -0.4,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  ),
                );
              },
            );
          },
        )
        .then((_) {
          // Delay disposal to ensure widget tree is fully cleaned up
          // This prevents "controller used after disposal" errors
          Future.delayed(const Duration(milliseconds: 200), () {
            try {
              controller.dispose();
            } catch (e) {
              // Controller already disposed or error occurred, ignore
            }
          });
        })
        .catchError((_) {
          // Dispose even if there's an error
          Future.delayed(const Duration(milliseconds: 200), () {
            try {
              controller.dispose();
            } catch (e) {
              // Controller already disposed or error occurred, ignore
            }
          });
        });
  }

  Widget _buildFeedbackCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your Feedback',
            style: TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1C1C1E),
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoadingFeedback)
            const Center(child: CupertinoActivityIndicator())
          else if (_feedbackError != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _feedbackError!,
                  style: const TextStyle(color: Color(0xFFB00020)),
                ),
                const SizedBox(height: 12),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  onPressed: _loadPatientFeedback,
                  child: const Text('Retry'),
                ),
              ],
            )
          else if (_patientFeedback.isEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "You haven't shared feedback yet. Let your nutritionist know how the plan is going.",
                  style: TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF6E6E73),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF007AFF), Color(0xFF0051D5)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color:
                            const Color(0xFF007AFF).withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: CupertinoButton(
                    borderRadius: BorderRadius.circular(14),
                    padding: EdgeInsets.zero,
                    onPressed: () => _openFeedbackSheet(),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(
                          CupertinoIcons.star_fill,
                          color: Colors.white,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Share Your Experience',
                          style: TextStyle(
                            fontFamily: '.SF Pro Text',
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.4,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          else
            Column(
              children: _patientFeedback
                  .map(
                    (entry) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: _FeedbackTile(
                        note: entry,
                        onEdit: entry.isMine
                            ? () => _openFeedbackSheet(existing: entry)
                            : null,
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildEducationalResourcesCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Educational Resources',
            style: TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1C1C1E),
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoadingResources)
            const Center(child: CupertinoActivityIndicator())
          else if (_resourcesError != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _resourcesError!,
                  style: const TextStyle(color: Color(0xFFB00020)),
                ),
                const SizedBox(height: 12),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  onPressed: _loadEducationalResources,
                  child: const Text('Retry'),
                ),
              ],
            )
          else if (_educationalResources.isEmpty)
            const Text(
              'No educational resources shared yet. Your nutritionist will share helpful articles and tips here.',
              style: TextStyle(
                fontFamily: '.SF Pro Text',
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: Color(0xFF6E6E73),
              ),
            )
          else ...[
            // Category Filter Chips
            Container(
              padding: const EdgeInsets.only(bottom: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ResourceCategoryChip(
                      label: 'Diet',
                      isSelected: _selectedResourceCategories.contains('Diet'),
                      onTap: () {
                        setState(() {
                          if (_selectedResourceCategories.contains('Diet')) {
                            _selectedResourceCategories.remove('Diet');
                          } else {
                            _selectedResourceCategories.add('Diet');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ResourceCategoryChip(
                      label: 'Monitoring',
                      isSelected: _selectedResourceCategories.contains(
                        'Monitoring',
                      ),
                      onTap: () {
                        setState(() {
                          if (_selectedResourceCategories.contains(
                            'Monitoring',
                          )) {
                            _selectedResourceCategories.remove('Monitoring');
                          } else {
                            _selectedResourceCategories.add('Monitoring');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ResourceCategoryChip(
                      label: 'Lifestyle',
                      isSelected: _selectedResourceCategories.contains(
                        'Lifestyle',
                      ),
                      onTap: () {
                        setState(() {
                          if (_selectedResourceCategories.contains(
                            'Lifestyle',
                          )) {
                            _selectedResourceCategories.remove('Lifestyle');
                          } else {
                            _selectedResourceCategories.add('Lifestyle');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ResourceCategoryChip(
                      label: 'Medical',
                      isSelected: _selectedResourceCategories.contains(
                        'Medical',
                      ),
                      onTap: () {
                        setState(() {
                          if (_selectedResourceCategories.contains('Medical')) {
                            _selectedResourceCategories.remove('Medical');
                          } else {
                            _selectedResourceCategories.add('Medical');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ResourceCategoryChip(
                      label: 'Cultural',
                      isSelected: _selectedResourceCategories.contains(
                        'Cultural',
                      ),
                      onTap: () {
                        setState(() {
                          if (_selectedResourceCategories.contains(
                            'Cultural',
                          )) {
                            _selectedResourceCategories.remove('Cultural');
                          } else {
                            _selectedResourceCategories.add('Cultural');
                          }
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            // Filtered Resources List
            Builder(
              builder: (context) {
                final filteredResources = _selectedResourceCategories.isEmpty
                    ? _educationalResources
                    : _educationalResources.where((resource) {
                        return _selectedResourceCategories.contains(
                          resource.category,
                        );
                      }).toList();

                if (filteredResources.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        _selectedResourceCategories.isEmpty
                            ? 'No educational resources available'
                            : 'No resources found for selected categories',
                        style: const TextStyle(
                          fontFamily: '.SF Pro Text',
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF6E6E73),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredResources.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final resource = filteredResources[index];
                    return GestureDetector(
                      onTap: () => _showEducationalResourceDetailDialog(
                        context,
                        title: resource.title,
                        description: resource.description,
                        image: resource.imageUrl ?? '',
                      ),
                      child: _EducationalResourceCard(
                        title: resource.title,
                        tip: resource.description.split('\n').first,
                        image: resource.imageUrl ?? '',
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExercisesCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF6B6B), Color(0xFFEE5A6F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  CupertinoIcons.sportscourt,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Exercises',
                style: TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1C1C1E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_isLoadingExercises)
            const Center(child: CupertinoActivityIndicator())
          else if (_exercisesError != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _exercisesError!,
                  style: const TextStyle(color: Color(0xFFB00020)),
                ),
                const SizedBox(height: 12),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  onPressed: _loadExercises,
                  child: const Text('Retry'),
                ),
              ],
            )
          else if (_exercises.isEmpty)
            const Text(
              'No exercises shared yet. Your nutritionist will share exercise routines here.',
              style: TextStyle(
                fontFamily: '.SF Pro Text',
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: Color(0xFF6E6E73),
              ),
            )
          else ...[
            // Exercise Category Filter Chips
            Container(
              padding: const EdgeInsets.only(bottom: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ExerciseCategoryChip(
                      label: 'Upper Body',
                      isSelected: _selectedExerciseCategories.contains('Upper Body'),
                      onTap: () {
                        setState(() {
                          if (_selectedExerciseCategories.contains('Upper Body')) {
                            _selectedExerciseCategories.remove('Upper Body');
                          } else {
                            _selectedExerciseCategories.add('Upper Body');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ExerciseCategoryChip(
                      label: 'Lower Body',
                      isSelected: _selectedExerciseCategories.contains('Lower Body'),
                      onTap: () {
                        setState(() {
                          if (_selectedExerciseCategories.contains('Lower Body')) {
                            _selectedExerciseCategories.remove('Lower Body');
                          } else {
                            _selectedExerciseCategories.add('Lower Body');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ExerciseCategoryChip(
                      label: 'Core',
                      isSelected: _selectedExerciseCategories.contains('Core'),
                      onTap: () {
                        setState(() {
                          if (_selectedExerciseCategories.contains('Core')) {
                            _selectedExerciseCategories.remove('Core');
                          } else {
                            _selectedExerciseCategories.add('Core');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ExerciseCategoryChip(
                      label: 'Cardio',
                      isSelected: _selectedExerciseCategories.contains('Cardio'),
                      onTap: () {
                        setState(() {
                          if (_selectedExerciseCategories.contains('Cardio')) {
                            _selectedExerciseCategories.remove('Cardio');
                          } else {
                            _selectedExerciseCategories.add('Cardio');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ExerciseCategoryChip(
                      label: 'Flexibility',
                      isSelected: _selectedExerciseCategories.contains('Flexibility'),
                      onTap: () {
                        setState(() {
                          if (_selectedExerciseCategories.contains('Flexibility')) {
                            _selectedExerciseCategories.remove('Flexibility');
                          } else {
                            _selectedExerciseCategories.add('Flexibility');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ExerciseCategoryChip(
                      label: 'Balance',
                      isSelected: _selectedExerciseCategories.contains('Balance'),
                      onTap: () {
                        setState(() {
                          if (_selectedExerciseCategories.contains('Balance')) {
                            _selectedExerciseCategories.remove('Balance');
                          } else {
                            _selectedExerciseCategories.add('Balance');
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _ExerciseCategoryChip(
                      label: 'Full Body',
                      isSelected: _selectedExerciseCategories.contains('Full Body'),
                      onTap: () {
                        setState(() {
                          if (_selectedExerciseCategories.contains('Full Body')) {
                            _selectedExerciseCategories.remove('Full Body');
                          } else {
                            _selectedExerciseCategories.add('Full Body');
                          }
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            // Filtered Exercises List
            Builder(
              builder: (context) {
                final filteredExercises = _selectedExerciseCategories.isEmpty
                    ? _exercises
                    : _exercises.where((exercise) {
                        return _selectedExerciseCategories.contains(
                          exercise.category,
                        );
                      }).toList();

                if (filteredExercises.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        _selectedExerciseCategories.isEmpty
                            ? 'No exercises available'
                            : 'No exercises found for selected categories',
                        style: const TextStyle(
                          fontFamily: '.SF Pro Text',
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF6E6E73),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredExercises.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final exercise = filteredExercises[index];
                    return _ExerciseCard(
                      exercise: exercise,
                      onTap: () => _showExerciseDetailDialog(context, exercise),
                    );
                  },
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  void _showExerciseDetailDialog(BuildContext context, SharedExercise exercise) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxDialogHeight = screenHeight * 0.85;

    showDialog(
      context: context,
      builder: (BuildContext context) {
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
                  // Header with gradient
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFFFF6B6B), Color(0xFFEE5A6F)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            CupertinoIcons.sportscourt,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                exercise.title,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  exercise.category,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Content (scrollable)
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Image if available
                          if (exercise.imageUrl != null && exercise.imageUrl!.isNotEmpty)
                            CachedNetworkImage(
                              imageUrl: exercise.imageUrl!,
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                height: 200,
                                color: const Color(0xFFF2F2F7),
                                child: const Center(child: CupertinoActivityIndicator()),
                              ),
                              errorWidget: (context, url, error) => Container(
                                height: 200,
                                color: const Color(0xFFF2F2F7),
                                child: const Icon(
                                  CupertinoIcons.photo,
                                  color: Color(0xFF8E8E93),
                                  size: 48,
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            // Sets/Reps if available
                            if (exercise.setsReps != null && exercise.setsReps!.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF34C759).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFF34C759).withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      CupertinoIcons.repeat,
                                      size: 24,
                                      color: Color(0xFF34C759),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Sets & Reps',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: Color(0xFF34C759),
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            exercise.setsReps!,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF1C1C1E),
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            // Description
                            if (exercise.description.isNotEmpty) ...[
                              const Text(
                                'Instructions',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF8E8E93),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              const SizedBox(height: 8),
                              // Use rich text if delta is available, otherwise plain text
                              if (exercise.descriptionDelta != null && exercise.descriptionDelta!.isNotEmpty)
                                _buildRichTextDelta(exercise.descriptionDelta!, exercise.description)
                              else
                                Text(
                                  exercise.description,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w400,
                                    color: Color(0xFF3C3C43),
                                    height: 1.5,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              const SizedBox(height: 16),
                            ],
                            // Video button if available
                            if (exercise.videoUrl != null && exercise.videoUrl!.isNotEmpty)
                              Container(
                                width: double.infinity,
                                height: 52,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFFF6B6B), Color(0xFFEE5A6F)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFFF6B6B).withValues(alpha: 0.3),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: CupertinoButton(
                                  borderRadius: BorderRadius.circular(14),
                                  padding: EdgeInsets.zero,
                                  onPressed: () async {
                                    final url = exercise.videoUrl!;
                                    try {
                                      await launchUrlString(
                                        url,
                                        mode: LaunchMode.externalApplication,
                                      );
                                    } catch (e) {
                                      if (context.mounted) {
                                        CustomDialogs.showErrorSnackBar(
                                          context,
                                          'Failed to open video: $e',
                                        );
                                      }
                                    }
                                  },
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        CupertinoIcons.play_circle_fill,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Watch Video',
                                        style: TextStyle(
                                          fontFamily: '.SF Pro Text',
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: -0.4,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            const SizedBox(height: 12),
                            // Shared date
                            Row(
                              children: [
                                const Icon(
                                  CupertinoIcons.calendar,
                                  size: 14,
                                  color: Color(0xFF8E8E93),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Shared: ${_formatExerciseDate(exercise.date)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF8E8E93),
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                              ],
                            ),
                          ),
                        ],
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

  /// Build rich text from delta JSON for exercise descriptions
  Widget _buildRichTextDelta(String delta, String fallback) {
    try {
      final deltaJson = jsonDecode(delta);
      final document = Document.fromJson(deltaJson);
      final controller = QuillController(
        document: document,
        selection: const TextSelection.collapsed(offset: 0),
      );

      return SizedBox(
        width: double.infinity,
        child: QuillEditor.basic(
          controller: controller,
          config: const QuillEditorConfig(
            placeholder: '',
            padding: EdgeInsets.zero,
            enableInteractiveSelection: false,
            showCursor: false,
          ),
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error parsing exercise description delta: $e');
      }
      // Fall back to plain text
      return Text(
        fallback,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: Color(0xFF3C3C43),
          height: 1.5,
          decoration: TextDecoration.none,
        ),
      );
    }
  }

  String _formatExerciseDate(DateTime date) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  void _showFullImageDialog(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.black,
                        child: Center(
                          child: CircularProgressIndicator(
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                : null,
                            color: Colors.white,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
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
              // Close button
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

  Widget _buildFormattedDescription(String description) {
    final List<TextSpan> spans = [];
    final lines = description.split('\n');

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      // Check for section headers (lines ending with :)
      if (line.trim().endsWith(':') &&
          line.length < 50 &&
          !line.startsWith('•')) {
        spans.add(
          TextSpan(
            text: '$line\n',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2196F3), // Blue for headers
              height: 1.6,
            ),
          ),
        );
        continue;
      }

      // Check for bullet points
      if (line.trim().startsWith('•')) {
        final parts = line.split(':');
        if (parts.length > 1) {
          // Bold the part before colon
          spans.add(
            TextSpan(
              text: '• ',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: '${parts[0].substring(1).trim()}: ',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF4CAF50), // Green for important terms
                height: 1.6,
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: '${parts.sublist(1).join(':')}\n',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
          );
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

      // Process regular text with special formatting
      final text = line;

      // Check for warning phrases first (multi-word)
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
        r'seek medical attention immediately',
        r'emergency medical care',
        r'diabetic ketoacidosis',
        r'severe hypoglycemia',
      ];

      // Check for important phrases
      final importantPhrases = [
        r'early detection',
        r'regular monitoring',
        r'comprehensive health check',
        r'medication adjustments',
        r'personalized target',
        r'blood sugar well-controlled',
        r'manage blood pressure',
        r'insulin sensitivity',
        r'blood glucose levels',
      ];

      int lastMatchEnd = 0;
      List<
        ({
          int start,
          int end,
          String text,
          Color color,
          FontWeight? weight,
          bool isWarning,
        })
      >
      matches = [];

      // Find all warning phrases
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

      // Find all important phrases
      for (final phrase in importantPhrases) {
        final regex = RegExp(phrase, caseSensitive: false);
        for (final match in regex.allMatches(text)) {
          // Don't add if already matched as warning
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

      // Find numbers and measurements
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

      // Find single warning/important words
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

      // Sort matches by start position
      matches.sort((a, b) => a.start.compareTo(b.start));

      // Remove overlapping matches (keep warnings first)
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
          // Replace non-warning with warning if they overlap
          filteredMatches.removeLast();
          filteredMatches.add(match);
        }
      }

      // Build text spans
      for (final match in filteredMatches) {
        // Add text before match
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

        // Add highlighted match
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

      // Add remaining text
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

      // Add newline if not last line
      if (i < lines.length - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return RichText(
      textAlign: TextAlign.justify,
      text: TextSpan(children: spans),
    );
  }

  void _showEducationalResourceDetailDialog(
    BuildContext context, {
    required String title,
    required String description,
    required String image,
  }) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxDialogHeight = screenHeight * 0.85;

    showDialog(
      context: context,
      builder: (BuildContext context) {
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
                  // Image with close button overlay
                  if (image.isNotEmpty)
                    ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                      child: Stack(
                        children: [
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).pop();
                              _showFullImageDialog(context, image);
                            },
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Image.network(
                                image,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                      if (loadingProgress == null) return child;
                                      return Container(
                                        color: Colors.grey[200],
                                        child: Center(
                                          child: CircularProgressIndicator(
                                            value:
                                                loadingProgress
                                                        .expectedTotalBytes !=
                                                    null
                                                ? loadingProgress
                                                          .cumulativeBytesLoaded /
                                                      loadingProgress
                                                          .expectedTotalBytes!
                                                : null,
                                          ),
                                        ),
                                      );
                                    },
                                errorBuilder: (context, error, stackTrace) {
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
                          // Close button overlay on image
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
                  // Content (scrollable)
                  Flexible(
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Title
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Description with formatting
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

  List<Widget> _buildRatingStars(double rating) {
    final stars = <Widget>[];
    for (var i = 1; i <= 5; i++) {
      final icon = rating >= i
          ? CupertinoIcons.star_fill
          : rating + 0.5 >= i
          ? CupertinoIcons.star_lefthalf_fill
          : CupertinoIcons.star;
      stars.add(
        Padding(
          padding: EdgeInsets.only(right: i == 5 ? 0 : 2),
          child: Icon(
            icon,
            size: 16,
            color: const Color(0xFFFFB800),
          ), // Muted iOS yellow
        ),
      );
    }
    return stars;
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF007AFF) // iOS blue
              : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF007AFF) // iOS blue
                : const Color(0xFFE5E5EA),
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? Colors.white : const Color(0xFF8E8E93),
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _ResourceCategoryChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ResourceCategoryChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF007AFF) // iOS blue
              : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF007AFF) // iOS blue
                : const Color(0xFFE5E5EA),
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? Colors.white : const Color(0xFF8E8E93),
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _EducationalResourceCard extends StatelessWidget {
  final String title;
  final String tip;
  final String image;

  const _EducationalResourceCard({
    required this.title,
    required this.tip,
    required this.image,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
              child: image.isNotEmpty
                  ? Image.network(
                      image,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          color: Colors.grey[200],
                          child: Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey[200],
                          child: const Icon(Icons.broken_image, size: 50),
                        );
                      },
                    )
                  : Container(
                      color: Colors.grey[200],
                      child: const Icon(
                        Icons.image,
                        size: 50,
                        color: Color(0xFF8E8E93),
                      ),
                    ),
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
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tip,
                  style: const TextStyle(
                    color: Color(0xFF8A8F98),
                    fontSize: 14,
                    decoration: TextDecoration.none,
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

class _FeedbackTile extends StatelessWidget {
  final NutritionistFeedback note;
  final VoidCallback? onEdit;

  const _FeedbackTile({required this.note, this.onEdit});

  @override
  Widget build(BuildContext context) {
    final baseTextStyle = CupertinoTheme.of(context).textTheme.textStyle;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFF8F9FA),
            const Color(0xFFFFFFFF),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE5E5EA),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Avatar/Initial
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF007AFF), Color(0xFF0051D5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    note.author.isNotEmpty ? note.author[0].toUpperCase() : '?',
                    style: const TextStyle(
                      fontFamily: '.SF Pro Display',
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.author,
                      style: baseTextStyle.copyWith(
                        fontFamily: '.SF Pro Text',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1C1C1E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      note.wasEdited && note.updatedAt != null
                          ? 'Updated ${_formatDate(note.updatedAt!)}'
                          : _formatDate(note.date),
                      style: baseTextStyle.copyWith(
                        fontFamily: '.SF Pro Text',
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF8E8E93),
                      ),
                    ),
                  ],
                ),
              ),
              // Rating badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFCC00).withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      CupertinoIcons.star_fill,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      note.rating.toStringAsFixed(1),
                      style: baseTextStyle.copyWith(
                        fontFamily: '.SF Pro Text',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              if (note.isMine && onEdit != null) ...[
                const SizedBox(width: 8),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: onEdit,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      CupertinoIcons.pencil,
                      size: 16,
                      color: Color(0xFF007AFF),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          // Divider
          Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFFE5E5EA).withValues(alpha: 0.0),
                  const Color(0xFFE5E5EA),
                  const Color(0xFFE5E5EA).withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            note.message,
            style: baseTextStyle.copyWith(
              fontFamily: '.SF Pro Text',
              fontSize: 15,
              fontWeight: FontWeight.w400,
              height: 1.5,
              color: const Color(0xFF3C3C43),
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final month = _monthShort(date.month);
    return '$month ${date.day}, ${date.year}';
  }

  static String _monthShort(int month) {
    const months = [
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
    return months[month - 1];
  }
}

class _NutritionistNoteTile extends StatelessWidget {
  final NutritionistNote note;

  const _NutritionistNoteTile({required this.note});

  @override
  Widget build(BuildContext context) {
    final baseTextStyle = CupertinoTheme.of(context).textTheme.textStyle;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              _FeedbackTile._formatDate(note.date),
              style: baseTextStyle.copyWith(
                fontFamily: '.SF Pro Text',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF8E8E93),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            note.message,
            style: baseTextStyle.copyWith(
              fontFamily: '.SF Pro Text',
              fontSize: 15,
              fontWeight: FontWeight.w400,
              height: 1.4,
              color: const Color(0xFF1C1C1E),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseCategoryChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ExerciseCategoryChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFFF6B6B) // Exercise red/coral color
              : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFFF6B6B)
                : const Color(0xFFE5E5EA),
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? Colors.white : const Color(0xFF8E8E93),
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  final SharedExercise exercise;
  final VoidCallback onTap;

  const _ExerciseCard({
    required this.exercise,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = exercise.imageUrl != null && exercise.imageUrl!.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image at top if available
            if (hasImage)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: CachedNetworkImage(
                  imageUrl: exercise.imageUrl!,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 160,
                    color: const Color(0xFFF2F2F7),
                    child: const Center(child: CupertinoActivityIndicator()),
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: 160,
                    color: const Color(0xFFF2F2F7),
                    child: const Icon(
                      CupertinoIcons.photo,
                      color: Color(0xFF8E8E93),
                      size: 48,
                    ),
                  ),
                ),
              ),
            // Header with icon, title, and category
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: hasImage
                    ? null
                    : LinearGradient(
                        colors: [
                          const Color(0xFFFF6B6B).withValues(alpha: 0.06),
                          const Color(0xFF4ECDC4).withValues(alpha: 0.06),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                borderRadius: hasImage
                    ? null
                    : const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF6B6B), Color(0xFFEE5A6F)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF6B6B).withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      CupertinoIcons.sportscourt,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1C1C1E),
                            letterSpacing: -0.3,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFFFF6B6B).withValues(alpha: 0.15),
                                const Color(0xFFEE5A6F).withValues(alpha: 0.15),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            exercise.category,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFFF6B6B),
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      CupertinoIcons.chevron_right,
                      color: Color(0xFF8E8E93),
                      size: 16,
                    ),
                  ),
                ],
              ),
            ),
            // Sets/Reps and Video button
            if (exercise.setsReps != null && exercise.setsReps!.isNotEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF34C759).withValues(alpha: 0.08),
                      const Color(0xFF30D158).withValues(alpha: 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF34C759).withValues(alpha: 0.2),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF34C759),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        CupertinoIcons.repeat,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        exercise.setsReps!,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1C1C1E),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    if (exercise.videoUrl != null && exercise.videoUrl!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF6B6B), Color(0xFFEE5A6F)],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF6B6B).withValues(alpha: 0.3),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.play_circle_fill,
                              size: 14,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Video',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            // Description preview
            if (exercise.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  exercise.description.split('\n').first,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF6E6E73),
                    height: 1.5,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            // Footer with date
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Color(0xFFF2F2F7),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      CupertinoIcons.calendar,
                      size: 12,
                      color: Color(0xFF007AFF),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Shared ${_formatDate(exercise.date)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8E8E93),
                      fontWeight: FontWeight.w500,
                      decoration: TextDecoration.none,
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

  static String _formatDate(DateTime date) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}
