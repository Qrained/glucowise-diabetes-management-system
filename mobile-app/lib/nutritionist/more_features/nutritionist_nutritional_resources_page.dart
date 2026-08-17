import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'dart:convert';
import '../../widgets/ios_back_button.dart';
import '../../utils/swipeable_page_route.dart';
import '../../utils/image_cache_utils.dart';
import '../../services/api_service.dart';
//import '../../config/api.dart';
import '../../widgets/custom_dialogs.dart';
import '../patients/patient_model.dart';
import '../patients/patient_service.dart';
import '../nutritionist_chat_detail.dart';
import 'nutritionist_new_resource_page.dart';

class NutritionistNutritionalResourcesPage extends StatefulWidget {
  final int nutritionistId;

  const NutritionistNutritionalResourcesPage({
    super.key,
    required this.nutritionistId,
  });

  @override
  State<NutritionistNutritionalResourcesPage> createState() =>
      _NutritionistNutritionalResourcesPageState();
}

class _NutritionistNutritionalResourcesPageState
    extends State<NutritionistNutritionalResourcesPage> {
  int _selectedCategory = 0; // 0 = Shareable, 1 = Exercises
  List<PatientModel> _patients = [];
  final Set<String> _selectedFilters = {}; // Selected category filters
  List<Map<String, dynamic>> _shareableResources = [];
  List<Map<String, dynamic>> _exercises = [];
  bool _isLoadingResources = false;
  bool _isLoadingExercises = false;

  @override
  void initState() {
    super.initState();
    _loadPatients();
    _loadShareableResources();
    _loadExercises();
  }

  Future<void> _loadPatients() async {
    try {
      final patients = await PatientService.getPatients(widget.nutritionistId);
      setState(() {
        _patients = patients;
      });
    } catch (e) {
      // Silently fail - patients list will remain empty
    }
  }

  Future<void> _loadShareableResources() async {
    setState(() => _isLoadingResources = true);
    try {
      // Fetch only active resources that are shareable (article, tip, infographic)
      final allResources = await ApiService.getNutritionalResources(
        isActive: true,
      );

      // Filter for shareable types and map field names
      final shareableResources = allResources
          .where((resource) {
            final type = resource['type'] as String?;
            return type == 'article' || type == 'tip' || type == 'infographic';
          })
          .map((resource) {
            // Map API field names to display field names
            final mapped = Map<String, dynamic>.from(resource);
            if (mapped.containsKey('imageUrl')) {
              mapped['image'] = mapped['imageUrl'];
            }
            // Ensure description/content are available
            if (!mapped.containsKey('description')) {
              mapped['description'] = null;
            }
            if (!mapped.containsKey('content')) {
              mapped['content'] = null;
            }
            // Delta fields are already mapped by backend (descriptionDelta, contentDelta)
            // Mark as user-created (has id from database)
            mapped['isUserCreated'] = true;
            return mapped;
          })
          .toList();

      setState(() {
        _shareableResources = shareableResources;
        _isLoadingResources = false;
      });
    } catch (e) {
      setState(() => _isLoadingResources = false);
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to load resources: $e',
        );
      }
    }
  }

  Future<void> _loadExercises() async {
    setState(() => _isLoadingExercises = true);
    try {
      // Fetch only active resources that are exercises
      final allResources = await ApiService.getNutritionalResources(
        isActive: true,
      );

      // Filter for exercise type and map field names
      final exercises = allResources
          .where((resource) {
            final type = resource['type'] as String?;
            return type == 'exercise';
          })
          .map((resource) {
            // Map API field names to display field names
            final mapped = Map<String, dynamic>.from(resource);
            if (mapped.containsKey('imageUrl')) {
              mapped['image'] = mapped['imageUrl'];
            }
            // Ensure description/content are available
            if (!mapped.containsKey('description')) {
              mapped['description'] = null;
            }
            if (!mapped.containsKey('content')) {
              mapped['content'] = null;
            }
            // Delta fields are already mapped by backend (descriptionDelta, contentDelta)
            // Mark as user-created (has id from database)
            mapped['isUserCreated'] = true;
            return mapped;
          })
          .toList();

      setState(() {
        _exercises = exercises;
        _isLoadingExercises = false;
      });
    } catch (e) {
      setState(() => _isLoadingExercises = false);
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to load exercises: $e',
        );
      }
    }
  }

  /// Refresh data for pull-to-refresh
  Future<void> _refreshData() async {
    // Clear image cache for all loaded resources to force reload
    final resourcesToClear = _selectedCategory == 0 ? _shareableResources : _exercises;
    await ImageCacheUtils.evictFromDataList(resourcesToClear);
    
    if (_selectedCategory == 0) {
      await _loadShareableResources();
    } else {
      await _loadExercises();
    }
  }

  /// Check if a resource is user-created (has an id from database)
  bool _isUserCreatedResource(Map<String, dynamic> resource) {
    return resource.containsKey('id') && resource['id'] != null;
  }

  /// Edit a user-created resource
  Future<void> _editResource(Map<String, dynamic> resource) async {
    final result = await Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (context) => NutritionistNewResourcePage(
          nutritionistId: widget.nutritionistId,
          existingResource: resource,
        ),
      ),
    );
    if (result == true && mounted) {
      // Refresh resources if updated (check type to refresh correct list)
      final resourceType = resource['type'] as String?;
      if (resourceType == 'exercise') {
        _loadExercises();
      } else {
        _loadShareableResources();
      }
    }
  }

  /// Delete a user-created resource
  Future<void> _deleteResource(Map<String, dynamic> resource) async {
    final resourceId = resource['id'] as int?;
    if (resourceId == null) return;

    // Show confirmation dialog
    final shouldDelete = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Delete Resource'),
        content: Text(
          'Are you sure you want to delete "${resource['title']}"? This action cannot be undone.',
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

    if (shouldDelete != true) return;

    try {
      await ApiService.deleteNutritionalResource(resourceId);
      if (mounted) {
        CustomDialogs.showSuccessSnackBar(
          context,
          'Resource deleted successfully',
        );
        // Refresh resources list (check type to refresh correct list)
        final resourceType = resource['type'] as String?;
        if (resourceType == 'exercise') {
          _loadExercises();
        } else {
          _loadShareableResources();
        }
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to delete resource: $e',
        );
      }
    }
  }

  Future<void> _shareResource(
    BuildContext context,
    Map<String, dynamic> resource,
  ) async {
    if (!mounted) return;

    if (_patients.isEmpty) {
      CustomDialogs.showInfoSnackBar(
        context,
        'No patients available to share with',
      );
      return;
    }

    // Filter out patients who have already received this resource
    final availablePatients = await _getAvailablePatients(resource);

    if (!mounted) return;
    if (availablePatients.isEmpty) {
      CustomDialogs.showInfoSnackBar(
        context,
        'This resource has already been shared with all your patients',
      );
      return;
    }

    // Show patient selection dialog
    if (!mounted) return;
    final selectedPatient = await showCupertinoModalPopup<PatientModel>(
      context: context,
      builder: (context) =>
          _PatientSelectionDialog(patients: availablePatients),
    );

    if (selectedPatient == null || !mounted) return;

    // Show loading indicator - use the widget's context, not the passed context
    if (!mounted) return;
    showCupertinoDialog(
      context: this.context,
      barrierDismissible: false,
      builder: (context) => const CupertinoAlertDialog(
        content: Padding(
          padding: EdgeInsets.all(16),
          child: CupertinoActivityIndicator(),
        ),
      ),
    );

    try {
      // Build message text
      String messageText = '';
      String emoji = '📚';

      if (resource['type'] == 'article' || resource['type'] == 'infographic') {
        emoji = '📚';
        messageText =
            '${resource['title']}\n\n${resource['description'] ?? ''}';
        if (resource['image'] != null &&
            resource['image'].toString().isNotEmpty) {
          messageText += '\n\n[View image: ${resource['image']}]';
        }
      } else if (resource['type'] == 'tip') {
        emoji = '💡';
        messageText =
            '${resource['title']}\n\n${resource['content'] ?? resource['description'] ?? ''}';
        if (resource['image'] != null &&
            resource['image'].toString().isNotEmpty) {
          messageText += '\n\n[View image: ${resource['image']}]';
        }
      } else if (resource['type'] == 'exercise') {
        // Exercise format expected by patient side
        emoji = '💪';
        messageText = '${resource['title']}\n\n${resource['description'] ?? ''}';
        // Add sets/reps if available
        final setsReps = resource['setsReps'] ?? resource['sets_reps'];
        if (setsReps != null && setsReps.toString().isNotEmpty) {
          messageText += '\n\nSets/Reps: $setsReps';
        }
        // Add video URL if available
        final videoUrl = resource['videoUrl'] ?? resource['video_url'];
        if (videoUrl != null && videoUrl.toString().isNotEmpty) {
          messageText += '\n\nVideo: $videoUrl';
        }
        // Add image if available
        if (resource['image'] != null &&
            resource['image'].toString().isNotEmpty) {
          messageText += '\n\n[View image: ${resource['image']}]';
        }
      } else {
        emoji = '📄';
        messageText =
            '${resource['title']}\n\n${resource['description'] ?? ''}';
      }

      final fullMessage = '$emoji $messageText';

      // Send message via API
      await ApiService.sendNutritionistMessage(
        nutritionistId: widget.nutritionistId,
        patientId: selectedPatient.id,
        message: fullMessage,
      );

      // Close loading dialog
      if (mounted) Navigator.of(this.context).pop();

      // Show success and offer to open chat
      if (mounted) {
        final shouldOpenChat = await showCupertinoDialog<bool>(
          context: this.context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Resource Shared'),
            content: Text(
              'Successfully shared "${resource['title']}" with ${selectedPatient.name}',
            ),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('OK'),
              ),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Open Chat'),
              ),
            ],
          ),
        );

        if (shouldOpenChat == true && mounted) {
          Navigator.push(
            this.context,
            SwipeablePageRoute.create(
              builder: (context) => NutritionistChatDetail(
                nutritionistId: widget.nutritionistId,
                patientId: selectedPatient.id,
                contactName: selectedPatient.name,
                contactImagePath: selectedPatient.profileImage,
              ),
            ),
          );
        }
      }
    } catch (e) {
      // Close loading dialog
      if (mounted) Navigator.of(this.context).pop();

      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          this.context,
          'Failed to share resource: $e',
        );
      }
    }
  }

  /// Get list of patients who haven't received this resource yet
  Future<List<PatientModel>> _getAvailablePatients(
    Map<String, dynamic> resource,
  ) async {
    final resourceTitle = resource['title'] as String;
    final availablePatients = <PatientModel>[];
    for (final patient in _patients) {
      try {
        // Check if this resource was already shared to this patient
        final messages = await ApiService.getNutritionistConversationMessages(
          nutritionistId: widget.nutritionistId,
          patientId: patient.id,
        );

        // Check if any message from nutritionist contains this resource title
        bool alreadyShared = false;
        for (final message in messages) {
          // Only check messages sent by the nutritionist
          final senderRole = (message['sender_role'] ?? '').toString();
          if (senderRole != 'nutritionist') continue;

          // The field name is 'message_text' based on the database schema
          final messageText = (message['message_text'] ?? '').toString();

          if (messageText.isEmpty) continue;

          // Check if message starts with resource emoji (📚, 💡, 📄, or 💪 for exercises)
          final hasResourceEmoji =
              messageText.startsWith('📚') ||
              messageText.startsWith('💡') ||
              messageText.startsWith('📄') ||
              messageText.startsWith('💪');

          if (!hasResourceEmoji) continue;

          // The message format is: "📚 Title\n\nDescription..."
          // Extract the title part (first line after emoji and space)
          final lines = messageText.split('\n');
          if (lines.isEmpty) continue;

          // First line should be: "📚 Title" or "📚  Title" (with possible space)
          final firstLine = lines[0].trim();
          // Remove emoji and any leading/trailing spaces
          final messageTitle = firstLine
              .replaceFirst(RegExp(r'^[📚💡📄💪]\s*'), '')
              .trim();

          // Compare titles (case-insensitive, ignore extra whitespace)
          final normalizedMessageTitle = messageTitle
              .toLowerCase()
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          final normalizedResourceTitle = resourceTitle
              .toLowerCase()
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();

          // Check if titles match exactly
          if (normalizedMessageTitle == normalizedResourceTitle) {
            alreadyShared = true;
            break;
          }

          // Also check if the title appears in the message (for partial matches)
          // Only if both are substantial length to avoid false positives
          if (normalizedMessageTitle.length >= 5 &&
              normalizedResourceTitle.length >= 5) {
            if (normalizedMessageTitle.contains(normalizedResourceTitle) ||
                normalizedResourceTitle.contains(normalizedMessageTitle)) {
              alreadyShared = true;
              break;
            }
          }

          // Fallback: Check if the entire message contains the resource title
          // This handles cases where title extraction might fail
          final normalizedFullMessage = messageText
              .toLowerCase()
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          if (normalizedFullMessage.contains(normalizedResourceTitle) &&
              normalizedResourceTitle.length >= 5) {
            alreadyShared = true;
            break;
          }
        }

        if (!alreadyShared) {
          availablePatients.add(patient);
        }
      } catch (e) {
        // If we can't check, exclude the patient to be safe
        // This prevents showing patients we can't verify
        // Only include if we're confident they haven't received it
        debugPrint('Error checking shared status for ${patient.name}: $e');
      }
    }

    return availablePatients;
  }

  @override
  Widget build(BuildContext context) {
    final shareableResources = _getShareableResources();
    final exercises = _getExercises();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: Text(
          _selectedCategory == 0 ? 'Nutritional Resources' : 'Exercises',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
            decoration: TextDecoration.none,
          ),
        ),
        centerTitle: true,
        actions: [
          // Show "+" button for both Shareable Content and Exercises tabs
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            onPressed: () async {
              // Determine default type based on selected tab
              String? defaultType;
              if (_selectedCategory == 1) {
                defaultType = 'exercise';
              }
              final result = await Navigator.push(
                context,
                SwipeablePageRoute.create(
                  builder: (context) => NutritionistNewResourcePage(
                    nutritionistId: widget.nutritionistId,
                    defaultType: defaultType,
                  ),
                ),
              );
              if (result == true && mounted) {
                // Refresh resources if a new one was added
                if (_selectedCategory == 0) {
                  _loadShareableResources();
                } else {
                  _loadExercises();
                }
              }
            },
            child: const Icon(
              CupertinoIcons.add,
              size: 24,
              color: Color(0xFF007AFF),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Category Tabs (iOS Segmented Control Style)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(
                      child: _CategoryTab(
                        label: 'Shareable Content',
                        isSelected: _selectedCategory == 0,
                        onTap: () {
                          setState(() {
                            _selectedCategory = 0;
                            _selectedFilters.clear(); // Clear filters when switching tabs
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _CategoryTab(
                        label: 'Exercises',
                        isSelected: _selectedCategory == 1,
                        onTap: () {
                          setState(() {
                            _selectedCategory = 1;
                            _selectedFilters.clear(); // Clear filters when switching tabs
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Resources List with pull-to-refresh
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshData,
                child: _selectedCategory == 0
                    ? _buildShareableResourcesList(shareableResources)
                    : _buildExercisesList(exercises),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShareableResourcesList(List<Map<String, dynamic>> resources) {
    // Show loading indicator
    if (_isLoadingResources) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 100),
          Center(child: CupertinoActivityIndicator()),
        ],
      );
    }

    // Filter resources by selected categories
    final filteredResources = _selectedFilters.isEmpty
        ? resources
        : resources.where((resource) {
            final category = resource['category'] as String?;
            return category != null && _selectedFilters.contains(category);
          }).toList();

    if (filteredResources.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 100),
          Center(
            child: Text(
              _selectedFilters.isEmpty
                  ? 'No shareable resources available'
                  : 'No resources found for selected categories',
              style: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 16,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      );
    }

    // Use ListView.builder with filter chips as first item for proper pull-to-refresh support
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: filteredResources.length + 1, // +1 for filter chips header
      itemBuilder: (context, index) {
        // First item is the filter chips
        if (index == 0) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
            margin: const EdgeInsets.only(bottom: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'Diet',
                    isSelected: _selectedFilters.contains('Diet'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Diet')) {
                          _selectedFilters.remove('Diet');
                        } else {
                          _selectedFilters.add('Diet');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Monitoring',
                    isSelected: _selectedFilters.contains('Monitoring'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Monitoring')) {
                          _selectedFilters.remove('Monitoring');
                        } else {
                          _selectedFilters.add('Monitoring');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Lifestyle',
                    isSelected: _selectedFilters.contains('Lifestyle'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Lifestyle')) {
                          _selectedFilters.remove('Lifestyle');
                        } else {
                          _selectedFilters.add('Lifestyle');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Medical',
                    isSelected: _selectedFilters.contains('Medical'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Medical')) {
                          _selectedFilters.remove('Medical');
                        } else {
                          _selectedFilters.add('Medical');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Cultural',
                    isSelected: _selectedFilters.contains('Cultural'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Cultural')) {
                          _selectedFilters.remove('Cultural');
                        } else {
                          _selectedFilters.add('Cultural');
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          );
        }

        // Resource items (index - 1 because first item is filter chips)
        final resourceIndex = index - 1;
        final resource = filteredResources[resourceIndex];
        final isUserCreated = _isUserCreatedResource(resource);

        final card = _ResourceCard(
          resource: resource,
          isShareable: true,
          isUserCreated: isUserCreated,
          onTap: () =>
              _showResourceDetail(context, resource, isShareable: true),
          onShare: () {
            // Use a post-frame callback to ensure context is valid
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _shareResource(this.context, resource);
              }
            });
          },
          onEdit: isUserCreated ? () => _editResource(resource) : null,
          onDelete: isUserCreated
              ? () => _deleteResource(resource)
              : null,
        );

        // Wrap card with horizontal padding
        final paddedCard = Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: resourceIndex < filteredResources.length - 1 ? 12 : 0,
          ),
          child: isUserCreated
              ? _SwipeableResourceCard(
                  key: ValueKey(resource['id']),
                  resource: resource,
                  child: card,
                  onEdit: () => _editResource(resource),
                  onDelete: () => _deleteResource(resource),
                )
              : card,
        );

        return paddedCard;
      },
    );
  }

  Widget _buildExercisesList(List<Map<String, dynamic>> exercises) {
    // Show loading indicator
    if (_isLoadingExercises) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 100),
          Center(child: CupertinoActivityIndicator()),
        ],
      );
    }

    // Filter exercises by selected categories
    final filteredExercises = _selectedFilters.isEmpty
        ? exercises
        : exercises.where((exercise) {
            final category = exercise['category'] as String?;
            return category != null && _selectedFilters.contains(category);
          }).toList();

    if (filteredExercises.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          // Show filter chips even when empty
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'Upper Body',
                    isSelected: _selectedFilters.contains('Upper Body'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Upper Body')) {
                          _selectedFilters.remove('Upper Body');
                        } else {
                          _selectedFilters.add('Upper Body');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Lower Body',
                    isSelected: _selectedFilters.contains('Lower Body'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Lower Body')) {
                          _selectedFilters.remove('Lower Body');
                        } else {
                          _selectedFilters.add('Lower Body');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Core',
                    isSelected: _selectedFilters.contains('Core'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Core')) {
                          _selectedFilters.remove('Core');
                        } else {
                          _selectedFilters.add('Core');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Cardio',
                    isSelected: _selectedFilters.contains('Cardio'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Cardio')) {
                          _selectedFilters.remove('Cardio');
                        } else {
                          _selectedFilters.add('Cardio');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Flexibility',
                    isSelected: _selectedFilters.contains('Flexibility'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Flexibility')) {
                          _selectedFilters.remove('Flexibility');
                        } else {
                          _selectedFilters.add('Flexibility');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Balance',
                    isSelected: _selectedFilters.contains('Balance'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Balance')) {
                          _selectedFilters.remove('Balance');
                        } else {
                          _selectedFilters.add('Balance');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Full Body',
                    isSelected: _selectedFilters.contains('Full Body'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Full Body')) {
                          _selectedFilters.remove('Full Body');
                        } else {
                          _selectedFilters.add('Full Body');
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 100),
          Center(
            child: Text(
              _selectedFilters.isEmpty
                  ? 'No exercises available'
                  : 'No exercises found for selected categories',
              style: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 16,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      );
    }

    // Use ListView.builder with filter chips as first item for proper pull-to-refresh support
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: filteredExercises.length + 1, // +1 for filter chips header
      itemBuilder: (context, index) {
        // First item is the filter chips for exercise categories
        if (index == 0) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'Upper Body',
                    isSelected: _selectedFilters.contains('Upper Body'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Upper Body')) {
                          _selectedFilters.remove('Upper Body');
                        } else {
                          _selectedFilters.add('Upper Body');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Lower Body',
                    isSelected: _selectedFilters.contains('Lower Body'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Lower Body')) {
                          _selectedFilters.remove('Lower Body');
                        } else {
                          _selectedFilters.add('Lower Body');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Core',
                    isSelected: _selectedFilters.contains('Core'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Core')) {
                          _selectedFilters.remove('Core');
                        } else {
                          _selectedFilters.add('Core');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Cardio',
                    isSelected: _selectedFilters.contains('Cardio'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Cardio')) {
                          _selectedFilters.remove('Cardio');
                        } else {
                          _selectedFilters.add('Cardio');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Flexibility',
                    isSelected: _selectedFilters.contains('Flexibility'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Flexibility')) {
                          _selectedFilters.remove('Flexibility');
                        } else {
                          _selectedFilters.add('Flexibility');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Balance',
                    isSelected: _selectedFilters.contains('Balance'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Balance')) {
                          _selectedFilters.remove('Balance');
                        } else {
                          _selectedFilters.add('Balance');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Full Body',
                    isSelected: _selectedFilters.contains('Full Body'),
                    onTap: () {
                      setState(() {
                        if (_selectedFilters.contains('Full Body')) {
                          _selectedFilters.remove('Full Body');
                        } else {
                          _selectedFilters.add('Full Body');
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          );
        }

        // Exercise items (index - 1 because first item is filter chips)
        final exerciseIndex = index - 1;
        final exercise = filteredExercises[exerciseIndex];
        final isUserCreated = _isUserCreatedResource(exercise);

        final card = _ResourceCard(
          resource: exercise,
          isShareable: true,
          isUserCreated: isUserCreated,
          onTap: () =>
              _showResourceDetail(context, exercise, isShareable: true),
          onShare: () {
            // Use a post-frame callback to ensure context is valid
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _shareResource(this.context, exercise);
              }
            });
          },
          onEdit: isUserCreated ? () => _editResource(exercise) : null,
          onDelete: isUserCreated ? () => _deleteResource(exercise) : null,
        );

        // Wrap user-created exercises with swipe actions
        if (isUserCreated) {
          // Add padding between cards
          final paddedCard = Padding(
            padding: const EdgeInsets.only(
              left: 16,
              right: 16,
              bottom: 12,
            ),
            child: _SwipeableResourceCard(
              key: ValueKey('exercise_${exercise['id']}'),
              resource: exercise,
              child: card,
              onEdit: () => _editResource(exercise),
              onDelete: () => _deleteResource(exercise),
            ),
          );
          return paddedCard;
        }

        // Add padding for non-swipeable cards
        return Padding(
          padding: const EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: 12,
          ),
          child: card,
        );
      },
    );
  }

  void _showResourceDetail(
    BuildContext context,
    Map<String, dynamic> resource, {
    required bool isShareable,
  }) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxDialogHeight = screenHeight * 0.85; // Max 85% of screen height
    final imageUrl = resource['image'] as String?;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final title = resource['title'] as String;
    final isExercise = resource['type'] == 'exercise';
    // Get exercise-specific fields
    final setsReps = resource['setsReps'] ?? resource['sets_reps'] as String?;
    final videoUrl = resource['videoUrl'] ?? resource['video_url'] as String?;
    // Get delta fields for rich text display
    final descriptionDelta = resource['descriptionDelta'] as String?;
    final contentDelta = resource['contentDelta'] as String?;
    // Get plain text as fallback
    final description = resource['description'] as String? ?? '';
    final content = resource['content'] as String? ?? '';
    final hasRichText =
        (descriptionDelta != null && descriptionDelta.isNotEmpty) ||
        (contentDelta != null && contentDelta.isNotEmpty);

    // Debug: Check if delta fields are present
    if (kDebugMode) {
      debugPrint(
        'Resource delta fields: descriptionDelta=${descriptionDelta != null && descriptionDelta.isNotEmpty}, contentDelta=${contentDelta != null && contentDelta.isNotEmpty}',
      );
    }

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
                  if (hasImage)
                    ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                      child: Stack(
                        children: [
                          GestureDetector(
                            onTap: () =>
                                _showFullImageDialog(context, imageUrl),
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: CachedNetworkImage(
                                imageUrl: ImageCacheUtils.getCacheBustedUrl(imageUrl),
                                fit: BoxFit.cover,
                                width: double.infinity,
                                placeholder: (context, url) => Container(
                                  color: Colors.grey[200],
                                  child: const Center(
                                    child: CupertinoActivityIndicator(),
                                  ),
                                ),
                                errorWidget: (context, url, error) => Container(
                                  color: Colors.grey[200],
                                  child: const Icon(
                                    Icons.broken_image,
                                    size: 50,
                                  ),
                                ),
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
                            // Sets/Reps for exercises
                            if (isExercise &&
                                setsReps != null &&
                                setsReps.toString().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF007AFF,
                                  ).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.only(top: 2),
                                      child: Icon(
                                        CupertinoIcons.repeat,
                                        size: 18,
                                        color: Color(0xFF007AFF),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        setsReps.toString(),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF007AFF),
                                          decoration: TextDecoration.none,
                                        ),
                                        maxLines: null, // Allow unlimited lines
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            // Description (if exists) - display separately
                            if (description.isNotEmpty ||
                                (descriptionDelta != null &&
                                    descriptionDelta.isNotEmpty)) ...[
                              if (hasRichText &&
                                  descriptionDelta != null &&
                                  descriptionDelta.isNotEmpty)
                                _buildRichTextDelta(
                                  descriptionDelta,
                                  description,
                                )
                              else if (description.isNotEmpty)
                                _buildFormattedDescription(description),
                              // 16px spacing between description and content (if content exists)
                              if (content.isNotEmpty ||
                                  (contentDelta != null &&
                                      contentDelta.isNotEmpty))
                                const SizedBox(height: 16),
                            ],
                            // Content (if exists) - display separately
                            if (content.isNotEmpty ||
                                (contentDelta != null &&
                                    contentDelta.isNotEmpty)) ...[
                              if (hasRichText &&
                                  contentDelta != null &&
                                  contentDelta.isNotEmpty)
                                _buildRichTextDelta(contentDelta, content)
                              else if (content.isNotEmpty)
                                _buildFormattedDescription(content),
                            ],
                            // Video link button for exercises
                            if (isExercise &&
                                videoUrl != null &&
                                videoUrl.toString().isNotEmpty) ...[
                              const SizedBox(height: 20),
                              CupertinoButton(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                color: const Color(0xFFFF3B30),
                                borderRadius: BorderRadius.circular(10),
                                onPressed: () async {
                                  final url = videoUrl.toString();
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
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      CupertinoIcons.play_circle_fill,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Watch Video',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            // 20px spacing before action buttons
                            const SizedBox(height: 20),
                            // Action buttons
                            Row(
                              children: [
                                Expanded(
                                  child: CupertinoButton(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    color: const Color(0xFFF2F2F7),
                                    borderRadius: BorderRadius.circular(10),
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    child: const Text(
                                      'Close',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF007AFF),
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                ),
                                if (isShareable) ...[
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: CupertinoButton(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      color: const Color(0xFF007AFF),
                                      borderRadius: BorderRadius.circular(10),
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                        // Use a post-frame callback to ensure context is valid
                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                              if (mounted) {
                                                _shareResource(
                                                  this.context,
                                                  resource,
                                                );
                                              }
                                            });
                                      },
                                      child: const Text(
                                        'Share',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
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
      },
    );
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
                  child: CachedNetworkImage(
                    imageUrl: ImageCacheUtils.getCacheBustedUrl(imageUrl),
                    fit: BoxFit.contain,
                    placeholder: (context, url) => Container(
                      color: Colors.black,
                      child: const Center(
                        child: CupertinoActivityIndicator(color: Colors.white),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.black,
                      child: const Center(
                        child: Icon(
                          Icons.broken_image,
                          size: 100,
                          color: Colors.white,
                        ),
                      ),
                    ),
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

  List<Map<String, dynamic>> _getShareableResources() {
    // Get hardcoded predefined resources
    final predefinedResources = _getPredefinedResources();

    // Combine predefined + user-created resources
    // User-created resources have an 'id' field from the database
    final allResources = [...predefinedResources, ..._shareableResources];

    return allResources;
  }

  List<Map<String, dynamic>> _getPredefinedResources() {
    // Hardcoded predefined resources
    return [
      // ========== DIET & NUTRITION ==========
      {
        'type': 'article',
        'title': 'Mindful Eating',
        'description':
            'Mindful eating involves paying full attention to your eating experience. When you eat slowly and consciously, you give your brain time to register that you\'re full, which can help prevent overeating. This practice helps you make better food choices, maintain portion control, and develop a healthier relationship with food.',
        'image':
            'https://images.onlymyhealth.com/imported/images/2023/August/26_Aug_2023/Main-mindful-eating.jpg',
        'category': 'Diet',
      },
      {
        'type': 'article',
        'title': 'Balanced Breakfast',
        'description':
            'A balanced breakfast that includes protein and fiber is crucial for starting your day. Protein helps you feel full longer and has minimal impact on blood sugar, while fiber slows down the absorption of carbohydrates. Good breakfast options include eggs with whole-grain toast, Greek yogurt with berries, or oatmeal with nuts and seeds.',
        'image':
            'https://images.unsplash.com/photo-1533089860892-a7c6f0a88666?w=800',
        'category': 'Diet',
      },
      {
        'type': 'article',
        'title': 'Healthy Carbohydrate Choices (Low GI Foods)',
        'description':
            'Choosing low glycemic index (GI) foods helps maintain stable blood sugar levels. Low GI foods are digested and absorbed slowly, causing a gradual rise in blood glucose.\n\nLow GI Foods (55 or less):\n• Whole grains: Oats, barley, brown rice\n• Legumes: Lentils, chickpeas, kidney beans\n• Most fruits: Apples, berries, oranges\n• Non-starchy vegetables: Broccoli, spinach, tomatoes\n\nHigh GI Foods to Limit:\n• White bread, white rice\n• Sugary cereals\n• Potatoes, watermelon\n• Processed snacks\n\nTip: Pair high GI foods with protein or healthy fats to slow absorption.',
        'image':
            'https://images.unsplash.com/photo-1490645935967-10de6ba17061?w=800',
        'category': 'Diet',
      },
      {
        'type': 'tip',
        'title': 'Smart Snacking',
        'content':
            'Choose snacks that combine protein and fiber to keep blood sugar stable. Good options include: apple slices with almond butter, Greek yogurt with berries, hummus with vegetables, or a handful of nuts. Avoid sugary snacks and processed foods that cause rapid blood sugar spikes.',
        'image':
            'https://lh3.googleusercontent.com/esVTZzNP4kL9LQwMWV0dN4nH9ZdWU6NDbQuvR2sqTINEXNo7YcfyD9TS5BpuvVgDlo4YVl_29XWv6Y_dv2wG=s800',
        'category': 'Diet',
      },
      {
        'type': 'infographic',
        'title': 'Portion Control (Plate Method)',
        'description':
            'The plate method is a simple visual guide for balanced meals:\n\n• Half your plate: Non-starchy vegetables (broccoli, spinach, peppers, carrots)\n• Quarter of your plate: Lean protein (chicken, fish, tofu, beans)\n• Quarter of your plate: Carbohydrates (brown rice, whole grain pasta, sweet potato)\n\nAdd a small serving of healthy fats (avocado, nuts, olive oil) and a serving of fruit or dairy on the side. This method helps control portions without counting calories.',
        'image':
            'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcT2ZqfSawPiaErzQkugejvRU21gTGdfHlW2zg&s',
        'category': 'Diet',
      },
      {
        'type': 'article',
        'title': 'Label Reading (Food Labels for Diabetes)',
        'description':
            'Understanding food labels helps you make better choices for diabetes management.\n\nKey Things to Check:\n• Total Carbohydrates: Most important for blood sugar control\n• Fiber: Subtract from total carbs for net carbs (fiber doesn\'t raise blood sugar)\n• Added Sugars: Limit these as much as possible\n• Serving Size: Compare to what you actually eat\n• Sodium: Important for blood pressure management\n\nLook for:\n• High fiber content (5g or more per serving)\n• Low added sugars\n• Whole grain ingredients listed first\n• Minimal processing\n\nAvoid foods with:\n• High fructose corn syrup\n• Trans fats (partially hydrogenated oils)\n• Excessive sodium',
        'image':
            'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQCNhTYIKrHSLRMsykeee6k7-XsCuQbr6ICAw&s',
        'category': 'Diet',
      },
      {
        'type': 'article',
        'title': 'Fiber-Rich Diet & Prebiotics',
        'description':
            'Fiber is essential for diabetes management as it slows carbohydrate absorption and improves blood sugar control.\n\nBenefits:\n• Slows glucose absorption\n• Improves insulin sensitivity\n• Supports gut health\n• Promotes satiety\n• Lowers cholesterol\n\nHigh-Fiber Foods:\n• Whole grains: Oats, quinoa, brown rice\n• Legumes: Beans, lentils, chickpeas\n• Vegetables: Broccoli, Brussels sprouts, carrots\n• Fruits: Berries, apples, pears (with skin)\n• Nuts and seeds: Almonds, chia seeds, flaxseeds\n\nPrebiotic Foods (feed good gut bacteria):\n• Garlic, onions, leeks\n• Bananas, apples\n• Oats, barley\n• Asparagus, artichokes\n\nAim for 25-30g of fiber per day.',
        'image':
            'https://isappscience.org/wp-content/uploads/2019/04/prebiotic-fiber-infographic-cropped-e1544661458303.png',
        'category': 'Diet',
      },
      {
        'type': 'tip',
        'title': 'Avoiding Sugary Beverages',
        'content':
            'Sugary drinks cause rapid blood sugar spikes. Replace sodas, fruit juices, and sweetened teas with water, sparkling water, unsweetened tea, or coffee. If you need flavor, add lemon, cucumber, or fresh mint. Limit diet sodas as they may still affect insulin sensitivity.',
        'image':
            'https://images.unsplash.com/photo-1544145945-f90425340c7e?w=800',
        'category': 'Diet',
      },
      {
        'type': 'article',
        'title': 'Carb Counting Essentials',
        'description':
            'Carbohydrate counting helps you match insulin doses to food intake and maintain stable blood sugar.\n\nBasics:\n• 1 carb serving = 15 grams of carbohydrates\n• Most people need 3-4 carb servings per meal\n• Check food labels for total carbohydrates\n\nCommon Carb Servings:\n• 1 slice bread = 15g carbs\n• 1/3 cup cooked rice = 15g carbs\n• 1 small apple = 15g carbs\n• 1/2 cup pasta = 15g carbs\n• 1 cup milk = 12g carbs\n\nTips:\n• Use measuring cups and food scales initially\n• Learn to estimate portions visually\n• Track carbs consistently\n• Work with your healthcare team to determine your carb-to-insulin ratio',
        'image':
            'https://i0.wp.com/images-prod.healthline.com/hlcmsresource/images/00_Diabetes-Mine/Post-Specific-Art/Carb-Counting-Diabetes_0.jpg?w=1155&h=1812',
        'category': 'Diet',
      },

      // ========== MONITORING & TRACKING ==========
      {
        'type': 'article',
        'title': 'Understanding HbA1c',
        'description':
            'HbA1c (Hemoglobin A1c) shows your average blood glucose levels over the past 2-3 months.\n\nTarget Ranges:\n• Well-controlled: Below 7.0% (below 53 mmol/mol)\n• Needs improvement: 7.0% to 8.0% (53-64 mmol/mol)\n• Poorly controlled: Above 8.0% (above 64 mmol/mol)\n\nYour doctor will help you set a personalized target based on your age, health conditions, and diabetes type. Lower HbA1c reduces the risk of diabetes complications like heart disease, kidney problems, and nerve damage. Regular monitoring every 3-6 months helps track your progress.',
        'image':
            'https://www.fitterfly.com/blog/wp-content/uploads/2022/04/HbA1c-Test-Chart-Hemoglobin-A1c.webp',
        'category': 'Monitoring',
      },
      {
        'type': 'article',
        'title': 'Protein in Urine (Proteinuria)',
        'description':
            'Proteinuria, or protein in urine, occurs when your kidneys allow protein to leak into your urine instead of keeping it in your blood. This is a serious concern for people with diabetes, as it can indicate kidney damage (diabetic nephropathy).\n\nPrevention and Management:\n• Keep blood sugar well-controlled (HbA1c below 7%)\n• Manage blood pressure (target: below 130/80 mmHg)\n• Take prescribed medications (ACE inhibitors or ARBs)\n• Regular urine tests to monitor protein levels\n• Maintain a healthy diet low in sodium and protein\n• Avoid smoking and limit alcohol\n\nEarly detection through regular urine tests allows for timely treatment to slow or prevent kidney damage.',
        'image': 'https://i.ytimg.com/vi/BnWEYLJVc4Q/hqdefault.jpg',
        'category': 'Monitoring',
      },
      {
        'type': 'article',
        'title': 'Regular Exercise',
        'description':
            'Regular physical activity is one of the most important factors in diabetes management. Exercise helps your muscles use glucose more effectively, which can lower blood sugar levels and improve insulin sensitivity.\n\nBenefits:\n• Improves insulin sensitivity\n• Lowers blood glucose\n• Aids weight management\n• Reduces stress\n• Improves cardiovascular health\n\nAim for at least 30 minutes of moderate-intensity exercise most days of the week. This can include activities like brisk walking, swimming, cycling, or dancing. Always consult with your healthcare provider before starting a new exercise routine.',
        'image':
            'https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?w=800',
        'category': 'Monitoring',
      },
      {
        'type': 'article',
        'title': 'Hypoglycemia Awareness & Management',
        'description':
            'Hypoglycemia (low blood sugar) occurs when blood glucose drops below 70 mg/dL (3.9 mmol/L).\n\nSymptoms:\n• Shakiness, sweating, dizziness\n• Confusion, irritability\n• Rapid heartbeat\n• Hunger, weakness\n• Blurred vision\n\nImmediate Treatment (15-15 Rule):\n• Consume 15g of fast-acting carbs (glucose tablets, juice, regular soda)\n• Wait 15 minutes\n• Check blood sugar again\n• Repeat if still below 70 mg/dL\n\nPrevention:\n• Eat regular meals and snacks\n• Don\'t skip meals\n• Monitor blood sugar regularly\n• Adjust insulin/medication as needed\n• Always carry fast-acting carbs\n\nIf severe hypoglycemia occurs (unable to eat/drink), seek emergency medical help immediately.',
        'image':
            'https://vesperrx.com/wp-content/uploads/2019/04/Awareness-and-Management-of-Hypoglycemia-1.webp',
        'category': 'Monitoring',
      },
      {
        'type': 'article',
        'title': 'Continuous Glucose Monitoring (CGM) Basics',
        'description':
            'Continuous Glucose Monitoring (CGM) systems provide real-time blood glucose readings throughout the day.\n\nBenefits:\n• See glucose trends and patterns\n• Get alerts for high/low glucose\n• Understand how food, exercise, and medication affect your levels\n• Make more informed decisions\n\nHow It Works:\n• Small sensor inserted under the skin\n• Measures glucose in interstitial fluid\n• Sends readings to a receiver or smartphone\n• Provides readings every few minutes\n\nKey Features:\n• Trend arrows showing direction of glucose\n• Alarms for high/low thresholds\n• Data sharing with healthcare providers\n• Historical data analysis\n\nCGM helps you identify patterns and make adjustments to improve diabetes management.',
        'image':
            'https://my.clevelandclinic.org/-/scassets/images/org/health/articles/continuous-glucose-monitoring-cgm',
        'category': 'Monitoring',
      },
      {
        'type': 'article',
        'title': 'Ketone Monitoring (When & Why)',
        'description':
            'Ketone monitoring is important for people with type 1 diabetes and sometimes type 2 diabetes.\n\nWhen to Check:\n• Blood sugar above 250 mg/dL (13.9 mmol/L)\n• During illness (cold, flu, infection)\n• When experiencing symptoms of high blood sugar\n• If you feel nauseous or vomit\n• If you have symptoms of diabetic ketoacidosis (DKA)\n\nTypes of Ketone Tests:\n• Blood ketone meter (most accurate)\n• Urine ketone strips (less accurate but convenient)\n\nWhat Results Mean:\n• Negative/Trace: Normal\n• Small: May need extra insulin and fluids\n• Moderate/Large: Contact healthcare provider immediately\n\nDiabetic Ketoacidosis (DKA) Symptoms:\n• High blood sugar\n• High ketone levels\n• Nausea, vomiting\n• Abdominal pain\n• Fruity-smelling breath\n• Confusion\n\nIf you have moderate or large ketones, seek medical attention immediately.',
        'image':
            'https://i.ytimg.com/vi/cLDaj8m4aPk/maxresdefault.jpg',
        'category': 'Monitoring',
      },
      {
        'type': 'article',
        'title': 'Cholesterol & Heart Health',
        'description':
            'People with diabetes are at higher risk for heart disease, making cholesterol management crucial.\n\nTarget Levels:\n• Total Cholesterol: Below 200 mg/dL\n• LDL (Bad) Cholesterol: Below 100 mg/dL (or below 70 mg/dL if high risk)\n• HDL (Good) Cholesterol: Above 40 mg/dL (men) or 50 mg/dL (women)\n• Triglycerides: Below 150 mg/dL\n\nLifestyle Changes:\n• Eat heart-healthy fats (olive oil, avocados, nuts)\n• Limit saturated and trans fats\n• Increase fiber intake\n• Exercise regularly\n• Maintain healthy weight\n• Don\'t smoke\n\nMedications:\n• Statins may be prescribed\n• Follow your doctor\'s recommendations\n• Get regular cholesterol checks (at least annually)\n\nManaging cholesterol reduces your risk of heart attack and stroke.',
        'image':
            'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcS7FlufOggRiFkKDHQ1yMIw1jaq0TYyC5zJBg&s',
        'category': 'Monitoring',
      },
      {
        'type': 'article',
        'title': 'Sleep & Blood Sugar Regulation',
        'description':
            'Quality sleep is essential for blood sugar control and overall diabetes management.\n\nHow Sleep Affects Blood Sugar:\n• Poor sleep increases insulin resistance\n• Disrupts hormones that regulate appetite\n• Affects glucose metabolism\n• Can lead to higher morning blood sugar\n\nSleep Recommendations:\n• Aim for 7-9 hours per night\n• Maintain consistent sleep schedule\n• Create a relaxing bedtime routine\n• Keep bedroom cool and dark\n• Avoid screens before bed\n\nSleep Disorders:\n• Sleep apnea is common in people with diabetes\n• Symptoms: Loud snoring, daytime fatigue\n• Treatment can improve blood sugar control\n\nTips for Better Sleep:\n• Avoid caffeine late in the day\n• Don\'t eat large meals before bed\n• Exercise regularly (but not too close to bedtime)\n• Manage stress\n• Check blood sugar before bed if needed',
        'image':
            'https://childrenwithdiabetes.com/wp-content/uploads/Diabetes-and-Sleep_News.png',
        'category': 'Monitoring',
      },

      // ========== LIFESTYLE & DAILY HABITS ==========
      {
        'type': 'tip',
        'title': 'Stay Hydrated',
        'content':
            'Drink a glass of water before each meal to aid digestion and feel fuller. Staying hydrated is essential for overall health, especially for people managing diabetes. Water helps your kidneys flush out excess glucose through urine. Aim to drink at least 8 glasses of water per day, and remember that water is the best choice for hydration without adding calories or affecting blood sugar.',
        'image':
            'https://empoweringhealthoptions.com/wp-content/uploads/2024/08/Benefits-of-staying-hydrated.jpg',
        'category': 'Lifestyle',
      },
      {
        'type': 'article',
        'title': 'Managing Stress (Cortisol & Blood Sugar)',
        'description':
            'Stress affects blood sugar levels through the release of stress hormones like cortisol and adrenaline.\n\nHow Stress Affects Diabetes:\n• Stress hormones raise blood sugar\n• Makes insulin less effective\n• Can lead to emotional eating\n• Disrupts sleep patterns\n\nStress Management Techniques:\n• Deep breathing exercises\n• Meditation or mindfulness\n• Regular physical activity\n• Adequate sleep\n• Time management\n• Social support\n• Hobbies and relaxation\n\nRecognize Stress Triggers:\n• Work pressure\n• Family responsibilities\n• Financial concerns\n• Health worries\n• Daily hassles\n\nWhen stressed, monitor your blood sugar more frequently and be mindful of emotional eating patterns.',
        'image':
            'https://www.mindspatelemed.com/wp-content/uploads/2025/01/How-Stress-Impact-Blood-Sugar.jpg',
        'category': 'Lifestyle',
      },
      {
        'type': 'article',
        'title': 'Medication Adherence & Reminder Tips',
        'description':
            'Taking medications as prescribed is crucial for diabetes management.\n\nWhy It Matters:\n• Prevents complications\n• Maintains stable blood sugar\n• Reduces risk of hospitalization\n• Improves quality of life\n\nTips for Better Adherence:\n• Use pill organizers\n• Set phone alarms or reminders\n• Link medication to daily routines (e.g., with meals)\n• Keep a medication log\n• Use medication reminder apps\n• Refill prescriptions before running out\n• Understand what each medication does\n\nCommon Barriers:\n• Forgetting doses\n• Cost concerns\n• Side effects\n• Complex regimens\n\nTalk to your healthcare provider if you\'re having trouble with medication adherence. They can help simplify your regimen or address concerns.',
        'image':
            'https://images.unsplash.com/photo-1587854692152-cbe660dbde88?w=800',
        'category': 'Lifestyle',
      },
      {
        'type': 'article',
        'title': 'Understanding Insulin Resistance',
        'description':
            'Insulin resistance occurs when your body\'s cells don\'t respond well to insulin, causing higher blood sugar levels.\n\nCauses:\n• Excess body weight (especially abdominal fat)\n• Physical inactivity\n• Genetics\n• Certain medications\n• Sleep problems\n\nImproving Insulin Sensitivity:\n• Lose weight if overweight\n• Exercise regularly (both cardio and strength training)\n• Eat a balanced diet\n• Get adequate sleep\n• Manage stress\n• Limit processed foods\n\nSigns of Insulin Resistance:\n• High fasting blood sugar\n• High HbA1c\n• Increased hunger\n• Fatigue\n• Difficulty losing weight\n\nWorking with your healthcare team to improve insulin sensitivity can reduce medication needs and improve blood sugar control.',
        'image':
            'https://www.forumhealthlascolinas.com/wp-content/uploads/2024/06/Insulin-Resistance-2.jpg',
        'category': 'Lifestyle',
      },
      {
        'type': 'article',
        'title': 'Healthy Sleep Routine',
        'description':
            'Establishing a healthy sleep routine is essential for diabetes management.\n\nBenefits of Good Sleep:\n• Better blood sugar control\n• Improved insulin sensitivity\n• Better mood and energy\n• Enhanced decision-making\n• Reduced stress\n\nCreating a Sleep Routine:\n• Go to bed and wake up at the same time daily\n• Create a relaxing pre-bed routine (reading, warm bath)\n• Keep bedroom cool (65-68°F or 18-20°C)\n• Make room dark and quiet\n• Avoid screens 1 hour before bed\n• Avoid large meals and caffeine before bedtime\n• Exercise regularly (but not too close to bedtime)\n\nIf you have trouble sleeping:\n• Limit daytime naps\n• Avoid alcohol before bed\n• Manage stress\n• Consider sleep hygiene practices\n• Talk to your doctor about sleep disorders',
        'image':
            'https://centershealthcare.com/wp-content/uploads/2022/08/071622.webp',
        'category': 'Lifestyle',
      },
      {
        'type': 'article',
        'title': 'Foot Care & Nerve Damage Prevention',
        'description':
            'Diabetes can cause nerve damage (neuropathy) and poor circulation, making foot care essential.\n\nDaily Foot Care:\n• Wash feet daily with warm (not hot) water\n• Dry feet thoroughly, especially between toes\n• Check feet daily for cuts, blisters, redness, or swelling\n• Moisturize feet (but not between toes)\n• Trim toenails straight across\n• Never walk barefoot\n\nWarning Signs:\n• Numbness or tingling\n• Burning or shooting pain\n• Loss of sensation\n• Sores that don\'t heal\n• Changes in foot shape\n• Changes in skin color or temperature\n\nWhen to See a Doctor:\n• Any foot injury or sore\n• Signs of infection\n• Changes in sensation\n• Persistent foot problems\n\nPrevention:\n• Keep blood sugar well-controlled\n• Regular foot exams by healthcare provider\n• Wear properly fitting shoes\n• Manage blood pressure and cholesterol',
        'image':
            'https://healthproofphysio.com/wp-content/uploads/2023/05/image-of-diabetic-foot-medical-diagram-768x576-1.webp',
        'category': 'Lifestyle',
      },

      // ========== MEDICAL & CONDITION-SPECIFIC ==========
      {
        'type': 'article',
        'title': 'Sick-Day Rules (Managing Diabetes During Illness)',
        'description':
            'Illness can cause blood sugar to rise, making diabetes management more challenging.\n\nSick-Day Guidelines:\n• Continue taking diabetes medications (unless advised otherwise)\n• Check blood sugar more frequently (every 2-4 hours)\n• Check for ketones if blood sugar is high\n• Stay hydrated (drink water, sugar-free fluids)\n• Try to eat normally if possible\n• Rest and monitor symptoms\n\nWhen to Call Your Doctor:\n• Blood sugar stays above 250 mg/dL (13.9 mmol/L)\n• Moderate or large ketones\n• Can\'t keep food or fluids down\n• Vomiting or diarrhea for more than 6 hours\n• Signs of dehydration\n• Confusion or difficulty breathing\n• Persistent high fever\n\nEmergency Situations:\n• Severe dehydration\n• Very high blood sugar with ketones\n• Signs of diabetic ketoacidosis (DKA)\n• Seek emergency medical care immediately\n\nPrepare a sick-day kit with: glucose meter, ketone strips, medications, contact numbers.',
        'image':
            'https://img1.wsimg.com/isteam/ip/8124f010-9532-400d-983d-f17d576b4e5e/diabetes-t1-sickness-plan.jpg',
        'category': 'Medical',
      },
      {
        'type': 'article',
        'title': 'Eye Health (Diabetic Retinopathy Prevention)',
        'description':
            'Diabetic retinopathy is a diabetes complication that affects the eyes.\n\nPrevention:\n• Keep blood sugar well-controlled (HbA1c below 7%)\n• Manage blood pressure\n• Control cholesterol\n• Get annual dilated eye exams\n• Don\'t smoke\n\nEarly Stages (Often No Symptoms):\n• Regular eye exams are crucial\n• Treatment can prevent vision loss\n\nWarning Signs:\n• Blurred or distorted vision\n• Floaters or dark spots\n• Difficulty reading\n• Poor night vision\n• Colors appear faded\n\nTreatment Options:\n• Laser treatment\n• Injections\n• Surgery\n• Better diabetes control\n\nAnnual eye exams are essential even if you have no symptoms. Early detection and treatment can prevent vision loss.',
        'image':
            'https://assets.lybrate.com/q_auto:eco,f_auto,w_450/eagle/uploads/168892f8a019755f255076432c98cb7a/573e82.png',
        'category': 'Medical',
      },
      {
        'type': 'article',
        'title': 'Kidney Health (General Overview)',
        'description':
            'Diabetes is a leading cause of kidney disease (diabetic nephropathy).\n\nProtecting Your Kidneys:\n• Keep blood sugar well-controlled\n• Manage blood pressure (target: below 130/80 mmHg)\n• Take prescribed medications (ACE inhibitors or ARBs)\n• Regular urine tests for protein\n• Annual blood tests (creatinine, eGFR)\n• Limit sodium intake\n• Stay hydrated\n• Avoid smoking\n\nEarly Signs:\n• Protein in urine (detected by tests)\n• Swelling in feet, ankles, or hands\n• Frequent urination\n• Fatigue\n\nStages of Kidney Disease:\n• Stage 1-2: Early, often no symptoms\n• Stage 3: Moderate, may have symptoms\n• Stage 4-5: Advanced, may need dialysis\n\nEarly detection and treatment can slow or prevent kidney damage. Regular monitoring is essential.',
        'image':
            'https://www.lifeextension.com/-/media/lef/Images/protocols/images/functions-of-kidney-001.jpg',
        'category': 'Medical',
      },
      {
        'type': 'article',
        'title': 'Blood Pressure Control Tips',
        'description':
            'High blood pressure increases the risk of heart disease, stroke, and kidney disease in people with diabetes.\n\nTarget Blood Pressure:\n• Below 130/80 mmHg (for most people with diabetes)\n• Your doctor may set a different target based on your situation\n\nLifestyle Changes:\n• Reduce sodium intake (aim for less than 2,300 mg/day)\n• Eat a heart-healthy diet (DASH diet)\n• Exercise regularly\n• Maintain healthy weight\n• Limit alcohol\n• Don\'t smoke\n• Manage stress\n• Get adequate sleep\n\nMedications:\n• May be prescribed if lifestyle changes aren\'t enough\n• Take as directed\n• Don\'t stop without doctor\'s approval\n\nMonitoring:\n• Check blood pressure regularly\n• Keep a log\n• Bring readings to doctor appointments\n\nControlling blood pressure reduces your risk of serious complications.',
        'image':
            'https://www.eternalhospital.com/uploadedfiles/gallery/1752042634_Control-High-BP-Naturally---7-Home-Remedies-for-Managing-High-Blood-Pressure.jpg',
        'category': 'Medical',
      },
      {
        'type': 'article',
        'title': 'Advanced Understanding of Insulin Resistance',
        'description':
            'Insulin resistance is a complex condition where cells become less responsive to insulin.\n\nMechanisms:\n• Fat cells release substances that interfere with insulin\n• Inflammation plays a role\n• Genetics and lifestyle factors combine\n\nRisk Factors:\n• Excess abdominal fat\n• Physical inactivity\n• Age\n• Family history\n• Polycystic ovary syndrome (PCOS)\n• Certain medications\n• Sleep disorders\n\nComplications:\n• Type 2 diabetes\n• Prediabetes\n• Heart disease\n• Fatty liver disease\n• Metabolic syndrome\n\nTreatment Approaches:\n• Weight loss (even 5-10% can help)\n• Regular exercise (both aerobic and resistance)\n• Medications (metformin, thiazolidinediones)\n• Dietary changes (low-carb, Mediterranean diet)\n• Stress management\n• Adequate sleep\n\nWorking closely with your healthcare team to address insulin resistance can improve outcomes and reduce medication needs.',
        'image':
            'https://lirp.cdn-website.com/69c0b277/dms3rep/multi/opt/Insulin+Resistance-640w.jpg',
        'category': 'Medical',
      },

      // ========== CULTURAL & SPECIAL OCCASIONS ==========
      {
        'type': 'article',
        'title': 'Fasting During Ramadan',
        'description':
            'Safe fasting during Ramadan requires careful planning, monitoring, and consultation with your healthcare team.\n\nBefore Fasting:\n• Consult your doctor or diabetes care team at least 1-2 months before Ramadan\n• Discuss medication adjustments (timing and dosages may need changes)\n• Get a comprehensive health check-up\n• Learn to recognize signs of dangerously low or high blood sugar\n\nDuring Fasting:\n• Monitor blood glucose levels regularly (this does not break the fast)\n• Break your fast immediately if blood sugar drops below 70 mg/dL (3.9 mmol/L) or rises above 300 mg/dL (16.7 mmol/L)\n• Stay hydrated during non-fasting hours (drink plenty of water)\n• Eat balanced meals at Suhoor (pre-dawn meal) and Iftar (evening meal)\n• Include complex carbohydrates, protein, and healthy fats\n• Avoid sugary and fried foods\n\nSuhoor (Pre-Dawn Meal) Tips:\n• Eat slowly digesting foods (whole grains, oats, beans)\n• Include protein (eggs, yogurt, nuts)\n• Drink plenty of water\n• Avoid simple sugars\n\nIftar (Evening Meal) Tips:\n• Break fast with dates and water (in moderation)\n• Start with a balanced meal including vegetables, lean protein, and whole grains\n• Avoid overeating\n• Stay active with light exercise after Iftar\n\nWho Should Not Fast:\n• People with poorly controlled diabetes\n• Those with severe complications (kidney disease, heart problems)\n• Pregnant women with diabetes\n• Elderly with multiple health conditions\n• Those who have had recent episodes of severe hypoglycemia or diabetic ketoacidosis\n\nRemember: Your health comes first. If fasting poses serious risks, religious exemptions may apply.',
        'image':
            'https://diahome.com/wp-content/uploads/2021/04/ramadan-diabetes.jpg',
        'category': 'Cultural',
      },
      {
        'type': 'article',
        'title': 'Eating Smart at Mamak / Hawker Stalls',
        'description':
            'Malaysian hawker stalls offer delicious food, but many dishes are high in carbs, sodium, and unhealthy fats. With smart choices, you can still enjoy these foods while managing diabetes.\n\nSmart Choices:\n• Nasi lemak: Ask for less rice, more cucumber and ikan bilis\n• Roti canai: Limit to 1 piece, pair with dal (lentil curry)\n• Char kway teow: Share a portion, ask for less oil\n• Laksa: Choose asam laksa (sour) over curry laksa\n• Satay: Good protein choice, limit peanut sauce\n• Yong tau foo: Excellent choice with vegetables and protein\n\nTips:\n• Ask for less rice/noodles\n• Request more vegetables\n• Avoid deep-fried options\n• Share portions\n• Choose grilled or steamed over fried\n• Limit sweet sauces and gravies\n• Drink water or unsweetened tea\n• Check blood sugar 2 hours after eating\n\nPortion Control:\n• Use the plate method\n• Fill half plate with vegetables if available\n• Eat slowly and mindfully\n• Stop when satisfied, not full\n\nRemember: Occasional treats are okay, but make most of your meals balanced and diabetes-friendly.',
        'image':
            'https://media.licdn.com/dms/image/v2/D5622AQE6o-fLsi-Llw/feedshare-shrink_800/B56ZRepeY.HoAg-/0/1736754720862?e=2147483647&v=beta&t=diR9WzSBpDtEsIZNU5rcB8BJNblqX3Hyls7euBTl9xM',
        'category': 'Cultural',
      },
      {
        'type': 'article',
        'title': 'Healthy Hari Raya Eating Tips',
        'description':
            'Hari Raya celebrations involve many traditional foods that can affect blood sugar. With planning, you can enjoy the festivities while managing diabetes.\n\nTraditional Foods & Smart Choices:\n• Ketupat: Limit to 1-2 pieces, pair with protein\n• Rendang: Good protein source, but watch portion size\n• Lemang: High in carbs, have a small piece\n• Satay: Excellent choice, limit peanut sauce\n• Lontong: Ask for more vegetables, less rice cakes\n• Kuih: Very high in sugar, limit to 1-2 small pieces\n\nTips for Celebrations:\n• Eat a balanced meal before visiting\n• Bring a healthy dish to share\n• Use smaller plates\n• Fill plate with protein and vegetables first\n• Limit sweet treats\n• Stay hydrated with water\n• Monitor blood sugar more frequently\n• Take a walk after meals if possible\n\nManaging Social Pressure:\n• Politely decline excessive food\n• Explain your dietary needs if comfortable\n• Focus on socializing, not just eating\n• Bring your own diabetes-friendly snacks\n\nRemember: It\'s okay to enjoy special occasions, but moderation is key. Plan ahead and make conscious choices.',
        'image':
            'https://www.greateasterntakaful.com/content/dam/corp-site/takaful/geltk/blog-sens/getb-marketing-blog-sens-healthy-eating-2.jpg',
        'category': 'Cultural',
      },
    ];
  }

  List<Map<String, dynamic>> _getPredefinedExercises() {
    return [
      {
        'type': 'exercise',
        'title': 'Brisk Walking',
        'description':
            'A simple and effective cardiovascular exercise that helps improve blood sugar control.\n\nBenefits:\n• Lowers blood glucose levels\n• Improves insulin sensitivity\n• Strengthens heart and lungs\n• Easy to do anywhere, no equipment needed\n\nInstructions:\n• Start with 10-15 minutes, gradually increase to 30 minutes\n• Walk at a pace where you can still talk but feel your heart rate increase\n• Aim for 150 minutes per week (5 days × 30 minutes)\n• Wear comfortable shoes and stay hydrated\n\nSafety Tips:\n• Check blood sugar before and after exercise\n• Carry a source of fast-acting glucose\n• If blood sugar is below 100 mg/dL, have a snack first\n• Stop if you feel dizzy or unwell',
        'category': 'Cardio',
        'setsReps': '30 minutes, 5 days per week',
        'image':
            'https://i.ytimg.com/vi/wUyYT1Vd00U/maxresdefault.jpg',
      },
      {
        'type': 'exercise',
        'title': 'Yoga for Diabetes',
        'description':
            'Gentle yoga poses and breathing exercises that help manage stress and improve flexibility.\n\nBenefits:\n• Reduces stress (which can raise blood sugar)\n• Improves flexibility and balance\n• Enhances insulin sensitivity\n• Promotes relaxation and better sleep\n\nBasic Poses:\n• Child\'s Pose: Calms the mind and stretches the back\n• Seated Forward Bend: Helps lower blood pressure\n• Legs Up the Wall: Improves circulation\n• Deep Breathing: Activates relaxation response\n\nInstructions:\n• Practice for 15-30 minutes daily\n• Focus on breathing and gentle movements\n• Listen to your body and don\'t overstretch\n• Consider joining a beginner yoga class\n\nSafety:\n• Avoid poses that compress the abdomen if you have diabetic gastroparesis\n• Be careful with balance poses if you have neuropathy\n• Stay hydrated throughout practice',
        'category': 'Flexibility',
        'image':
            'https://www.fitsri.com/wp-content/uploads/2023/06/Best-Yoga-Poses-for-Diabetes-1024x683.jpg',
      },
      {
        'type': 'exercise',
        'title': 'Bodyweight Squats',
        'description':
            'A fundamental lower body exercise that strengthens legs and glutes while improving insulin sensitivity.\n\nBenefits:\n• Increases muscle mass (muscle uses glucose for energy)\n• Improves insulin sensitivity\n• Strengthens legs, glutes, and core\n• No equipment needed\n\nInstructions:\n• Stand with feet shoulder-width apart\n• Lower your body as if sitting in a chair\n• Keep knees behind toes and chest up\n• Push through heels to return to standing\n• Start with 2-3 sets of 10-15 reps\n\nSafety Tips:\n• Check blood sugar before starting\n• Start light and progress slowly\n• If you have retinopathy, avoid heavy lifting\n• Warm up and cool down properly\n• Stop if you feel any joint pain',
        'category': 'Lower Body',
        'setsReps': '2-3 sets × 10-15 reps',
        'image':
            'https://workoutlabs.com/wp-content/uploads/watermarked/Bodyweight_Squat_F_WorkoutLabs.png',
      },
      {
        'type': 'exercise',
        'title': 'Wall Push-Ups',
        'description':
            'A beginner-friendly upper body exercise that builds strength without requiring floor work.\n\nBenefits:\n• Strengthens chest, shoulders, and arms\n• Improves insulin sensitivity\n• Safe for beginners or those with balance issues\n• Can be done anywhere with a wall\n\nInstructions:\n• Stand facing a wall, arms length away\n• Place hands on wall at shoulder height\n• Lower body toward wall, then push back\n• Keep body straight from head to heels\n• Start with 2-3 sets of 8-12 reps\n\nSafety Tips:\n• Start with easier angle (farther from wall)\n• Progress by moving closer to wall\n• Stop if you feel shoulder or wrist pain\n• Check blood sugar before exercise',
        'category': 'Upper Body',
        'setsReps': '2-3 sets × 8-12 reps',
        'image':
            'https://www.inspireusafoundation.org/file/2023/06/wall-push-up-benefits-1024x576.png',
      },
      {
        'type': 'exercise',
        'title': 'Chair Sit-to-Stand',
        'description':
            'A safe exercise that strengthens legs and improves balance, perfect for beginners.\n\nBenefits:\n• Strengthens quadriceps and glutes\n• Improves balance and coordination\n• Safe for people with mobility limitations\n• No equipment needed (just a chair)\n\nInstructions:\n• Sit on edge of sturdy chair, feet flat on floor\n• Stand up without using hands if possible\n• Lower back down slowly and controlled\n• Repeat for 2-3 sets of 10-15 reps\n\nSafety Tips:\n• Use a stable chair without wheels\n• Have support nearby if needed\n• Start with using hands if necessary\n• Progress to no hands as you get stronger',
        'category': 'Lower Body',
        'setsReps': '2-3 sets × 10-15 reps',
        'image':
            'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcTdYhUh7yDDZPLzvMLdq40ZFi3Gvn0I2kpWJg&s',
      },
      {
        'type': 'exercise',
        'title': 'Seated Leg Lifts',
        'description':
            'A safe seated exercise that strengthens leg muscles without requiring standing balance.\n\nBenefits:\n• Strengthens quadriceps\n• Improves circulation\n• Safe for people with balance issues\n• Can be done at home or office\n\nInstructions:\n• Sit in sturdy chair with back support\n• Lift one leg straight out, hold for 2 seconds\n• Lower slowly and repeat\n• Alternate legs or do all reps on one side\n• Complete 2 sets of 10-15 reps per leg\n\nSafety Tips:\n• Keep back against chair back\n• Don\'t hold breath during exercise\n• Stop if you feel knee pain\n• Great for beginners or those with neuropathy',
        'category': 'Lower Body',
        'setsReps': '2 sets × 10-15 reps per leg',
        'image':
            'https://liftmanual.com/wp-content/uploads/2023/04/seated-leg-raise.jpg',
      },
      {
        'type': 'exercise',
        'title': 'Chair Exercises',
        'description':
            'Safe exercises you can do while seated, perfect for those with mobility limitations or starting out.\n\nBenefits:\n• Safe for people with balance issues\n• No equipment needed\n• Can be done at home or office\n• Improves circulation and muscle tone\n\nExercises:\n• Seated leg lifts: 10-15 reps per leg\n• Seated marching: 20-30 steps\n• Arm circles: 10 forward, 10 backward\n• Seated toe taps: 15-20 reps\n• Seated twists: 10 reps each side\n\nInstructions:\n• Sit in a sturdy chair with back support\n• Perform each exercise for 1-2 minutes\n• Rest 30 seconds between exercises\n• Complete the full set 2-3 times\n\nSafety:\n• Choose a stable chair without wheels\n• Keep feet flat on the floor when not moving legs\n• Stop if you feel any pain or discomfort\n• Great for beginners or those with neuropathy',
        'category': 'Full Body',
        'image':
            'https://i.etsystatic.com/57327234/r/il/8a6246/7127812082/il_340x270.7127812082_64ty.jpg',
      },
    ];
  }

  List<Map<String, dynamic>> _getExercises() {
    final predefinedExercises = _getPredefinedExercises();
    final allExercises = [...predefinedExercises, ..._exercises];
    return allExercises;
  }

  /// Build rich text from a single delta field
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
        debugPrint('Error parsing delta: $e');
      }
      // Fall back to plain text
      return _buildFormattedDescription(fallback);
    }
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
}

class _CategoryTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF007AFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? Colors.white : const Color(0xFF8E8E93),
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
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
          color: isSelected ? const Color(0xFF007AFF) : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF007AFF)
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

class _ResourceCard extends StatelessWidget {
  final Map<String, dynamic> resource;
  final bool isShareable;
  final bool isUserCreated;
  final VoidCallback onTap;
  final VoidCallback? onShare;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _ResourceCard({
    required this.resource,
    required this.isShareable,
    this.isUserCreated = false,
    required this.onTap,
    this.onShare,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage =
        resource['image'] != null && resource['image'].toString().isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasImage)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: CachedNetworkImage(
                  imageUrl: ImageCacheUtils.getCacheBustedUrl(resource['image'] as String),
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 180,
                    color: const Color(0xFFF2F2F7),
                    child: const Center(child: CupertinoActivityIndicator()),
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: 180,
                    color: const Color(0xFFF2F2F7),
                    child: const Icon(
                      CupertinoIcons.photo,
                      color: Color(0xFF8E8E93),
                      size: 48,
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (resource['category'] != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        resource['category'] as String,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF8E8E93),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  if (resource['category'] != null) const SizedBox(height: 8),
                  Text(
                    resource['title'] as String,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1C1C1E),
                      letterSpacing: -0.4,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    resource['description'] ?? resource['content'] ?? '',
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF8E8E93),
                      height: 1.4,
                      decoration: TextDecoration.none,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (isShareable && onShare != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: onShare,
                          minimumSize: Size(0, 0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF007AFF),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.paperplane_fill,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Share',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwipeableResourceCard extends StatefulWidget {
  final Map<String, dynamic> resource;
  final Widget child;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SwipeableResourceCard({
    required super.key,
    required this.resource,
    required this.child,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_SwipeableResourceCard> createState() => _SwipeableResourceCardState();
}

class _SwipeableResourceCardState extends State<_SwipeableResourceCard> {
  double _dragOffset = 0.0;
  static const double _actionWidth = 80.0;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          // Action buttons (behind the card)
          Positioned.fill(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // Edit button
                Container(
                  width: _actionWidth,
                  decoration: const BoxDecoration(color: Color(0xFF007AFF)),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        setState(() => _dragOffset = 0.0);
                        widget.onEdit();
                      },
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              CupertinoIcons.pencil,
                              color: Colors.white,
                              size: 24,
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Edit',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Delete button
                Container(
                  width: _actionWidth,
                  decoration: const BoxDecoration(color: Color(0xFFFF3B30)),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        setState(() => _dragOffset = 0.0);
                        widget.onDelete();
                      },
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              CupertinoIcons.delete,
                              color: Colors.white,
                              size: 24,
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Delete',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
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
          ),
          // Swipeable card
          GestureDetector(
            onHorizontalDragUpdate: (details) {
              if (details.delta.dx < 0) {
                // Swiping left (reveal actions)
                setState(() {
                  _dragOffset = (_dragOffset + details.delta.dx).clamp(
                    -(_actionWidth * 2),
                    0.0,
                  );
                });
              } else if (details.delta.dx > 0) {
                // Swiping right (hide actions)
                setState(() {
                  _dragOffset = (_dragOffset + details.delta.dx).clamp(
                    -(_actionWidth * 2),
                    0.0,
                  );
                });
              }
            },
            onHorizontalDragEnd: (details) {
              // Snap to nearest position
              if (_dragOffset < -_actionWidth) {
                setState(() => _dragOffset = -(_actionWidth * 2));
              } else {
                setState(() => _dragOffset = 0.0);
              }
            },
            child: Transform.translate(
              offset: Offset(_dragOffset, 0),
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}

class _PatientSelectionDialog extends StatelessWidget {
  final List<PatientModel> patients;

  const _PatientSelectionDialog({required this.patients});

  @override
  Widget build(BuildContext context) {
    return CupertinoActionSheet(
      title: const Text('Select Patient to Share With'),
      message: Text(
        '${patients.length} patient${patients.length != 1 ? 's' : ''} available',
      ),
      actions: patients.map((patient) {
        return CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(patient),
          child: Text(patient.name),
        );
      }).toList(),
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
    );
  }
}
