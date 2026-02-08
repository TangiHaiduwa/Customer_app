// lib/widgets/job_notification_widget.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:handl_2/services/job_matching_service.dart';

class JobNotificationWidget extends StatefulWidget {
  const JobNotificationWidget({super.key});

  @override
  State<JobNotificationWidget> createState() => _JobNotificationWidgetState();
}

class _JobNotificationWidgetState extends State<JobNotificationWidget> {
  final _jobService = JobMatchingService();
  final List<Map<String, dynamic>> _pendingJobs = [];
  Map<String, dynamic>? _currentJob;
  bool _showNotification = false;

  @override
  void initState() {
    super.initState();
    _setupListeners();
  }

  void _setupListeners() {
    _jobService.newJobsStream.listen((job) {
      _addJobNotification(job);
    });

    _jobService.jobUpdatesStream.listen((update) {
      _handleJobUpdate(update);
    });
  }

  void _addJobNotification(Map<String, dynamic> job) {
    if (!mounted) return;

    setState(() {
      _pendingJobs.add(job);
      _currentJob = job;
      _showNotification = true;

      // Auto-dismiss after 30 seconds
      Future.delayed(const Duration(seconds: 30), () {
        if (mounted && _currentJob?['id'] == job['id']) {
          _dismissNotification();
        }
      });
    });
  }

  void _handleJobUpdate(Map<String, dynamic> update) {
    if (!mounted) return;

    // Remove if job was accepted/rejected
    if (update['status'] == 'accepted' || update['status'] == 'rejected') {
      setState(() {
        _pendingJobs.removeWhere((job) => job['id'] == update['id']);
        if (_currentJob?['id'] == update['id']) {
          _dismissNotification();
        }
      });
    }
  }

  void _dismissNotification() {
    if (!mounted) return;

    setState(() {
      _showNotification = false;
      _currentJob = null;

      // Show next job if available
      if (_pendingJobs.isNotEmpty) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted && _pendingJobs.isNotEmpty) {
            setState(() {
              _currentJob = _pendingJobs.removeAt(0);
              _showNotification = true;
            });
          }
        });
      }
    });
  }

  Future<void> _acceptJob() async {
    if (_currentJob == null) return;

    final result = await _jobService.acceptJob(_currentJob!['id'] as String);

    if (mounted) {
      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] as String? ?? 'Job accepted!'),
            backgroundColor: Colors.green,
          ),
        );
        _dismissNotification();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] as String? ?? 'Failed to accept job'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _rejectJob() async {
    if (_currentJob == null) return;

    final result = await _jobService.rejectJob(_currentJob!['id'] as String);

    if (mounted) {
      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] as String? ?? 'Job declined'),
            backgroundColor: Colors.orange,
          ),
        );
        _dismissNotification();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] as String? ?? 'Failed to decline job'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_showNotification || _currentJob == null) {
      return const SizedBox.shrink();
    }

    final booking = _currentJob!['booking'] as Map<String, dynamic>;
    final service = booking['service_categories']?['name'] ?? 'Service';
    final customer = booking['users']?['full_name'] ?? 'Customer';
    final amount = booking['total_price']?.toStringAsFixed(0) ?? '0';
    final distance = _currentJob!['distance_km']?.toStringAsFixed(1) ?? '0.0';
    final matchScore = _currentJob!['match_score']?.toStringAsFixed(0) ?? '0';

    return Positioned(
      top: MediaQuery.of(context).padding.top + 10,
      left: 16,
      right: 16,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Material(
          key: ValueKey(_currentJob!['id']),
          elevation: 8,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF0A5C36), width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    const Icon(
                      Icons.work_outline_rounded,
                      color: Color(0xFF0A5C36),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'New Job Available',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_pendingJobs.length > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A5C36).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '+${_pendingJobs.length - 1} more',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF0A5C36),
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: _dismissNotification,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Service info
                Text(
                  service,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 8),

                // Customer and distance
                Row(
                  children: [
                    const Icon(Icons.person_outline_rounded, size: 16),
                    const SizedBox(width: 4),
                    Text(customer, style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 16),
                    const Icon(Icons.location_on_outlined, size: 16),
                    const SizedBox(width: 4),
                    Text('${distance}km', style: const TextStyle(fontSize: 14)),
                  ],
                ),

                const SizedBox(height: 8),

                // Price and match score
                Row(
                  children: [
                    const Icon(Icons.attach_money_rounded,
                        color: Color(0xFF0A5C36)),
                    const SizedBox(width: 4),
                    Text(
                      'N\$$amount',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A5C36),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: int.parse(matchScore) > 70
                            ? Colors.green.withOpacity(0.1)
                            : Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$matchScore% match',
                        style: TextStyle(
                          color: int.parse(matchScore) > 70
                              ? Colors.green.shade700
                              : Colors.orange.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _rejectJob,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.grey),
                          foregroundColor: Colors.grey.shade700,
                        ),
                        child: const Text('Decline'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _acceptJob,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A5C36),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Accept'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _jobService.dispose();
    super.dispose();
  }
}