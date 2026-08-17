import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'patient_model.dart';

class PatientListItem extends StatelessWidget {
  final PatientModel patient;
  final VoidCallback onTap;

  const PatientListItem({super.key, required this.patient, required this.onTap});

  Color _getStatusColor(String statusColor) {
    try {
      return Color(int.parse(statusColor.replaceFirst('#', '0xFF')));
    } catch (e) {
      return const Color(0xFF2DAA60); // Default green
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor(patient.statusColor);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.only(bottom: 12),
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
          child: Row(
            children: [
              // Profile Avatar
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: CupertinoColors.systemGrey4,
                ),
                child: ClipOval(
                  child: patient.profileImage != null &&
                          patient.profileImage!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: patient.profileImage!,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: CupertinoColors.systemGrey4,
                            child: const Center(
                              child: CupertinoActivityIndicator(),
                            ),
                          ),
                          errorWidget: (context, url, error) => const Icon(
                            CupertinoIcons.person_fill,
                            color: CupertinoColors.systemGrey,
                            size: 28,
                          ),
                        )
                      : const Icon(
                          CupertinoIcons.person_fill,
                          color: CupertinoColors.systemGrey,
                          size: 28,
                        ),
                ),
              ),
              const SizedBox(width: 16),

              // Patient Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Name
                    Text(
                      patient.name,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1C1C1E),
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Health Goal, Status, and Time
                    Row(
                      children: [
                        // Health Goal
                        if (patient.healthGoal != null &&
                            patient.healthGoal!.isNotEmpty)
                          Flexible(
                            child: Text(
                              patient.healthGoal!,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 13,
                                    color: const Color(0xFF6E6E73),
                                    fontWeight: FontWeight.w400,
                                    decoration: TextDecoration.none,
                                  ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          )
                        else
                          Text(
                            'No Goal',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontSize: 13,
                                  color: const Color(0xFF6E6E73),
                                  fontWeight: FontWeight.w400,
                                  decoration: TextDecoration.none,
                                ),
                          ),
                        const SizedBox(width: 6),
                        const Text(
                          '·',
                          style: TextStyle(color: Color(0xFFC7C7CC)),
                        ),
                        const SizedBox(width: 6),
                        // Status
                        Text(
                          patient.status,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontSize: 13,
                                color: statusColor,
                                fontWeight: FontWeight.w400,
                                decoration: TextDecoration.none,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Chevron
              const Icon(
                CupertinoIcons.chevron_right,
                color: Color(0xFFC7C7CC),
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
