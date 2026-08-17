import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'patient_model.dart';
import 'patient_service.dart';
import 'patient_list_item.dart';
import 'nutritionist_patient_detail_page.dart';

class PatientPage extends StatefulWidget {
  final int nutritionistId;
  final String initialTab; // 'Pending' or 'Patients'

  const PatientPage({
    super.key,
    required this.nutritionistId,
    this.initialTab = 'Pending',
  });

  @override
  State<PatientPage> createState() => _PatientPageState();
}

class _PatientPageState extends State<PatientPage> {
  List<PatientModel> _patients = [];
  bool _isLoading = true;
  String _searchQuery = '';
  late String _selectedTab; // 'Pending' or 'Patients'
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
    _loadClients();
    _searchController.addListener(
      () => setState(() => _searchQuery = _searchController.text),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadClients() async {
    setState(() => _isLoading = true);
    try {
      final filter = _selectedTab == 'Pending' ? 'pending' : 'approved';
      final patients = await PatientService.getClients(widget.nutritionistId, filter: filter);
      setState(() {
        _patients = patients;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading patients: $e')));
      }
    }
  }

  List<PatientModel> get _filteredClients {
    if (_searchQuery.isEmpty) return _patients;
    final query = _searchQuery.toLowerCase();
    return _patients
        .where(
          (patient) =>
              patient.name.toLowerCase().contains(query) ||
              (patient.email?.toLowerCase().contains(query) ?? false),
        )
        .toList();
  }

  void _onTabChanged(String tab) {
    setState(() {
      _selectedTab = tab;
    });
    _loadClients();
  }

  Future<void> _approvePatient(PatientModel patient) async {
    if (patient.requestId == null) return;
    
    try {
      await PatientService.approvePatient(widget.nutritionistId, patient.requestId!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${patient.name} has been approved')),
        );
        _loadClients();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error approving patient: $e')),
        );
      }
    }
  }

  Future<void> _rejectPatient(PatientModel patient) async {
    if (patient.requestId == null) return;

    final reasonController = TextEditingController();
    String? selectedReason;

    // Predefined rejection reasons
    final List<String> predefinedReasons = [
      'Sorry, I am fully booked at the moment',
      'I am not accepting new patients right now',
      'Your health goals are outside my specialization',
      'I recommend finding a nutritionist closer to your location',
      'Other (please specify below)',
    ];

    final result = await showCupertinoModalPopup<Map<String, dynamic>?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Container(
          height: MediaQuery.of(context).size.height * 0.65,
          decoration: const BoxDecoration(
            color: CupertinoColors.systemBackground,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFE5E5EA),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.pop(context, null),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 17,
                          color: Color(0xFF007AFF),
                        ),
                      ),
                    ),
                    const Text(
                      'Reject Request',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1C1C1E),
                        fontFamily: '.SF Pro Text',
                        decoration: TextDecoration.none,
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        String finalReason = '';
                        if (selectedReason != null) {
                          if (selectedReason == 'Other (please specify below)') {
                            finalReason = reasonController.text.trim();
                          } else {
                            finalReason = selectedReason!;
                            if (reasonController.text.trim().isNotEmpty) {
                              finalReason += ' - ${reasonController.text.trim()}';
                            }
                          }
                        } else {
                          finalReason = reasonController.text.trim();
                        }

                        if (finalReason.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please select or enter a reason'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                          return;
                        }

                        Navigator.pop(context, {'reason': finalReason});
                      },
                      child: const Text(
                        'Confirm',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.destructiveRed,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Select a reason:',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF8E8E93),
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Predefined reasons list
                      ...predefinedReasons.map((reason) => GestureDetector(
                        onTap: () {
                          setDialogState(() {
                            selectedReason = reason;
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: selectedReason == reason
                                ? const Color(0xFFE8F0FE)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selectedReason == reason
                                  ? const Color(0xFF007AFF)
                                  : const Color(0xFFE5E5EA),
                              width: selectedReason == reason ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  reason,
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: const Color(0xFF1C1C1E),
                                    fontWeight: selectedReason == reason
                                        ? FontWeight.w500
                                        : FontWeight.normal,
                                    fontFamily: '.SF Pro Text',
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ),
                              if (selectedReason == reason)
                                const Icon(
                                  CupertinoIcons.checkmark_circle_fill,
                                  color: Color(0xFF007AFF),
                                  size: 22,
                                ),
                            ],
                          ),
                        ),
                      )),

                      const SizedBox(height: 20),
                      const Text(
                        'Additional details (optional):',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF8E8E93),
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 12),

                      CupertinoTextField(
                        controller: reasonController,
                        placeholder: 'Add more context or a personalized message...',
                        placeholderStyle: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF8E8E93),
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
                        ),
                        maxLines: 4,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFFE5E5EA)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF1C1C1E),
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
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

    if (result != null && result['reason'] != null) {
      try {
        await PatientService.rejectPatient(
          widget.nutritionistId,
          patient.requestId!,
          result['reason'],
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${patient.name}\'s request has been declined'),
              backgroundColor: const Color(0xFF34C759),
            ),
          );
          _loadClients();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error rejecting patient: $e'),
              backgroundColor: CupertinoColors.destructiveRed,
            ),
          );
        }
      }
    }
  }

  void _onClientTap(PatientModel patient) {
    Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (context) => PatientDetailPage(
          patient: patient,
          nutritionistId: widget.nutritionistId,
        ),
      ),
    );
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
          'Patients',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
            decoration: TextDecoration.none,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search Bar
            Padding(
              padding: const EdgeInsets.all(20),
              child: _SearchBar(controller: _searchController),
            ),

            // Tab Selector (Pending / Patients)
            _TabSelector(
              selectedTab: _selectedTab,
              onTabChanged: _onTabChanged,
            ),

            const SizedBox(height: 20),

            // Patient List with pull-to-refresh
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadClients,
                child: _isLoading
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 100),
                          Center(child: CupertinoActivityIndicator()),
                        ],
                      )
                    : _filteredClients.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                          _EmptyState(hasSearch: _searchQuery.isNotEmpty),
                        ],
                      )
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        children: _filteredClients
                            .map(
                              (patient) => _selectedTab == 'Pending'
                                  ? _PendingClientCard(
                                      patient: patient,
                                      onViewProfile: () => _onClientTap(patient),
                                      onApprove: () => _approvePatient(patient),
                                      onReject: () => _rejectPatient(patient),
                                    )
                                  : PatientListItem(
                                      patient: patient,
                                      onTap: () => _onClientTap(patient),
                                    ),
                            )
                            .toList(),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Search Bar Widget
class _SearchBar extends StatelessWidget {
  final TextEditingController controller;

  const _SearchBar({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            // Softer, more diffuse shadow – closer to iOS search appearance
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: controller,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 17,
            color: const Color(0xFF1C1C1E),
            decoration: TextDecoration.none,
          ),
          decoration: InputDecoration(
            hintText: 'Search patients...',
            hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              color: const Color(0xFF8E8E93),
              decoration: TextDecoration.none,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            prefixIcon: const Icon(
              CupertinoIcons.search,
              color: Color(0xFF8E8E93),
              size: 18,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
        ),
      ),
    );
  }
}

// Tab Selector Widget
class _TabSelector extends StatelessWidget {
  final String selectedTab;
  final ValueChanged<String> onTabChanged;

  const _TabSelector({
    required this.selectedTab,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _TabButton(
              label: 'Pending',
              isSelected: selectedTab == 'Pending',
              onTap: () => onTabChanged('Pending'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _TabButton(
              label: 'Patients',
              isSelected: selectedTab == 'Patients',
              onTap: () => onTabChanged('Patients'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? CupertinoColors.activeBlue : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: isSelected
              ? null
              : Border.all(color: const Color(0xFFE5E5EA), width: 1),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: CupertinoColors.activeBlue.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (label == 'Pending')
                Icon(
                  CupertinoIcons.clock,
                  size: 16,
                  color: isSelected ? Colors.white : const Color(0xFFFF9500),
                ),
              if (label == 'Patients')
                Icon(
                  CupertinoIcons.person_2_fill,
                  size: 16,
                  color: isSelected ? Colors.white : const Color(0xFF34C759),
                ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : const Color(0xFF1C1C1E),
                  decoration: TextDecoration.none,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Pending Patient Card Widget
class _PendingClientCard extends StatelessWidget {
  final PatientModel patient;
  final VoidCallback onViewProfile;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _PendingClientCard({
    required this.patient,
    required this.onViewProfile,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFE066), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFE066).withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Yellow pending banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFFFFF9E6),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(15),
                topRight: Radius.circular(15),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  CupertinoIcons.clock,
                  color: Color(0xFFFF9500),
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Pending Request',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE066),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'New',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1C1C1E),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Patient info section
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    // Profile Image with online indicator
                    Stack(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFFF2F2F7),
                          ),
                          child: ClipOval(
                            child: patient.profileImage != null &&
                                    patient.profileImage!.isNotEmpty
                                ? Image.network(
                                    patient.profileImage!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => Icon(
                                      CupertinoIcons.person_fill,
                                      color: Color(0xFF8E8E93),
                                      size: 28,
                                    ),
                                  )
                                : Icon(
                                    CupertinoIcons.person_fill,
                                    color: Color(0xFF8E8E93),
                                    size: 28,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patient.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            patient.email ?? 'No email',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF8E8E93),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (patient.phone != null && patient.phone!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                const Icon(
                                  CupertinoIcons.phone_fill,
                                  size: 12,
                                  color: Color(0xFF8E8E93),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  patient.phone!,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF8E8E93),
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
                const SizedBox(height: 16),
                
                // Action buttons - Modern Design
                Row(
                  children: [
                    // View Profile button
                    Expanded(
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: onViewProfile,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(
                              color: const Color(0xFF007AFF),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.eye_fill,
                                size: 16,
                                color: Color(0xFF007AFF),
                              ),
                              SizedBox(width: 6),
                              Text(
                                'View',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF007AFF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Approve button
                    Expanded(
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: onApprove,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF34C759), Color(0xFF30D158)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF34C759).withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.checkmark_circle_fill,
                                size: 17,
                                color: Colors.white,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Approve',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Reject button
                    Expanded(
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: onReject,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFF3B30), Color(0xFFFF453A)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFF3B30).withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.xmark_circle_fill,
                                size: 17,
                                color: Colors.white,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Reject',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Empty State Widget
class _EmptyState extends StatelessWidget {
  final bool hasSearch;

  const _EmptyState({required this.hasSearch});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            CupertinoIcons.person_2,
            size: 48,
            color: Color(0xFFC7C7CC),
          ),
          const SizedBox(height: 16),
          Text(
            hasSearch ? 'No patients found' : 'No patients yet',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1C1C1E),
              decoration: TextDecoration.none,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasSearch
                ? 'Try adjusting your search or filters'
                : 'Patients will appear here once they select you',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF6E6E73).withValues(alpha: 0.6),
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

