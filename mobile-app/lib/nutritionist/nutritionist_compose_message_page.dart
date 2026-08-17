import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../widgets/ios_back_button.dart';
import 'nutritionist_chat_detail.dart';
import 'patients/patient_model.dart';
import 'patients/patient_service.dart';
import '../config/api.dart';
import '../utils/swipeable_page_route.dart';

class NutritionistComposeMessagePage extends StatefulWidget {
  final int nutritionistId;

  const NutritionistComposeMessagePage({
    super.key,
    required this.nutritionistId,
  });

  @override
  State<NutritionistComposeMessagePage> createState() =>
      _NutritionistComposeMessagePageState();
}

class _NutritionistComposeMessagePageState
    extends State<NutritionistComposeMessagePage> {
  final TextEditingController _searchController = TextEditingController();
  List<PatientModel> _allPatients = [];
  List<PatientModel> _filteredPatients = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPatients();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredPatients = _allPatients;
      } else {
        _filteredPatients = _allPatients
            .where((patient) =>
                patient.name.toLowerCase().contains(query) ||
                (patient.email?.toLowerCase().contains(query) ?? false))
            .toList();
      }
    });
  }

  Future<void> _loadPatients() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final patients = await PatientService.getPatients(
        widget.nutritionistId,
        filter: 'approved', // Only show approved patients
      );

      if (mounted) {
        setState(() {
          _allPatients = patients;
          _filteredPatients = patients;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _onPatientTap(PatientModel patient) {
    // Navigate to chat detail page with this patient
    Navigator.pushReplacement(
      context,
      SwipeablePageRoute.create(
        builder: (context) => NutritionistChatDetail(
          nutritionistId: widget.nutritionistId,
          patientId: patient.id,
          contactName: patient.name,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'New Message',
          style: TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: CupertinoSearchTextField(
              controller: _searchController,
              placeholder: 'Search patients',
              style: const TextStyle(
                fontSize: 16,
                color: Color(0xFF1C1C1E),
              ),
              placeholderStyle: const TextStyle(
                fontSize: 16,
                color: Color(0xFF8E8E93),
              ),
            ),
          ),

          // Patient list
          Expanded(
            child: _buildContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: CupertinoActivityIndicator(),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                CupertinoIcons.exclamationmark_triangle,
                size: 48,
                color: Color(0xFF8E8E93),
              ),
              const SizedBox(height: 16),
              Text(
                'Failed to load patients',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[800],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  color: Color(0xFF8E8E93),
                ),
              ),
              const SizedBox(height: 24),
              CupertinoButton.filled(
                onPressed: _loadPatients,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_filteredPatients.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _searchController.text.isEmpty
                    ? CupertinoIcons.person_2
                    : CupertinoIcons.search,
                size: 48,
                color: const Color(0xFF8E8E93),
              ),
              const SizedBox(height: 16),
              Text(
                _searchController.text.isEmpty
                    ? 'No approved patients yet'
                    : 'No patients found',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF8E8E93),
                ),
              ),
              if (_searchController.text.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Patients will appear here once they request your services',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: Color(0xFF8E8E93),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _filteredPatients.length,
      separatorBuilder: (context, index) => const Divider(
        height: 1,
        indent: 76,
        color: Color(0xFFE5E5EA),
      ),
      itemBuilder: (context, index) {
        final patient = _filteredPatients[index];
        return _PatientListTile(
          patient: patient,
          onTap: () => _onPatientTap(patient),
        );
      },
    );
  }
}

class _PatientListTile extends StatelessWidget {
  final PatientModel patient;
  final VoidCallback onTap;

  const _PatientListTile({
    required this.patient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = patient.profileImage != null &&
        patient.profileImage!.isNotEmpty;

    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Profile image
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFE5E5EA),
                  image: hasImage
                      ? DecorationImage(
                          image: NetworkImage(
                            '${ApiConfig.baseUrl}/uploads/profile_images/${patient.profileImage}',
                          ),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: !hasImage
                    ? const Icon(
                        CupertinoIcons.person_fill,
                        size: 24,
                        color: Color(0xFF8E8E93),
                      )
                    : null,
              ),
              const SizedBox(width: 12),

              // Patient info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      patient.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1C1C1E),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (patient.email != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        patient.email!,
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF8E8E93),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),

              // Chevron
              const Icon(
                CupertinoIcons.chevron_right,
                size: 20,
                color: Color(0xFFC7C7CC),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
