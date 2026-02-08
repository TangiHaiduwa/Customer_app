// lib/services/job_matching_service.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:handl_2/services/notification_service.dart';

class JobMatchingService {
  static final JobMatchingService _instance = JobMatchingService._internal();
  factory JobMatchingService() => _instance;
  JobMatchingService._internal();

  final _supabase = Supabase.instance.client;
  final _notificationService = NotificationService();

  // Stream controllers
  final _newJobsController = StreamController<Map<String, dynamic>>.broadcast();
  final _jobUpdatesController = StreamController<Map<String, dynamic>>.broadcast();

  // State
  String? _currentProviderId;
  bool _isActive = false;
  Position? _currentLocation;
  Timer? _locationTimer;

  // Realtime subscriptions
  StreamSubscription? _jobMatchesSubscription;
  StreamSubscription? _bookingsSubscription;

  Stream<Map<String, dynamic>> get newJobsStream => _newJobsController.stream;
  Stream<Map<String, dynamic>> get jobUpdatesStream => _jobUpdatesController.stream;

  /// Initialize the service
  Future<void> initialize(String providerId) async {
    if (_isActive) return;

    _currentProviderId = providerId;

    try {
      print('🚀 Initializing job matching for provider: $providerId');

      // 1. Request permissions
      await _requestPermissions();

      // 2. Get current location
      await _updateCurrentLocation();

      // 3. Mark provider as available
      await _setProviderAvailability(true);

      // 4. Setup real-time subscriptions
      await _setupRealtimeSubscriptions();

      // 5. Load any pending jobs
      await _loadPendingJobs();

      // 6. Start location updates
      _startLocationUpdates();

      _isActive = true;

      print('✅ Job matching service ready');
    } catch (e) {
      print('❌ Failed to initialize job matching: $e');
      rethrow;
    }
  }

  /// Request necessary permissions
  Future<void> _requestPermissions() async {
    // Check location permission
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permissions are required to receive jobs');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permissions are permanently denied. Please enable them in settings.');
    }
  }

  /// Get and update current location
  Future<void> _updateCurrentLocation() async {
    try {
      _currentLocation = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );

      print('📍 Location updated: ${_currentLocation!.latitude}, ${_currentLocation!.longitude}');

      // Update location in database
      await _supabase.from('users').update({
        'latitude': _currentLocation!.latitude,
        'longitude': _currentLocation!.longitude,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', _currentProviderId!);

    } catch (e) {
      print('⚠️ Could not get location: $e');
    }
  }

  /// Set provider availability
  Future<void> _setProviderAvailability(bool isAvailable) async {
    try {
      await _supabase
          .from('service_providers')
          .update({
        'is_available': isAvailable,
        'last_active_at': DateTime.now().toUtc().toIso8601String(),
      })
          .eq('id', _currentProviderId!);

      print(isAvailable ? '✅ Provider marked as available' : '⏸️ Provider marked as unavailable');
    } catch (e) {
      print('Error updating availability: $e');
    }
  }

  /// Setup real-time subscriptions
  Future<void> _setupRealtimeSubscriptions() async {
    try {
      // Subscribe to INSERT events on job_matches for this provider
      _jobMatchesSubscription = _supabase
          .from('job_matches')
          .stream(primaryKey: ['id'])
          .eq('provider_id', _currentProviderId!)
          .listen((List<Map<String, dynamic>> data) {
        if (data.isNotEmpty) {
          for (var job in data) {
            if (job['status'] == 'sent') {
              _handleNewJobMatch(job);
            } else {
              _handleJobMatchUpdate(job);
            }
          }
        }
      });

      // Subscribe to UPDATE events on bookings for this provider
      _bookingsSubscription = _supabase
          .from('bookings')
          .stream(primaryKey: ['id'])
          .eq('provider_id', _currentProviderId!)
          .listen((List<Map<String, dynamic>> data) {
        if (data.isNotEmpty) {
          for (var booking in data) {
            _handleBookingUpdate(booking);
          }
        }
      });

      print('📡 Subscribed to real-time updates');
    } catch (e) {
      print('Error setting up subscriptions: $e');
    }
  }

  /// Load pending jobs from database (FIXED - no subcategories)
  Future<void> _loadPendingJobs() async {
    try {
      final response = await _supabase
          .from('job_matches')
          .select('''
            *,
            bookings(
              *,
              service_categories(name, icon_name),
              users!customer_id(full_name, phone)
            )
          ''')
          .eq('provider_id', _currentProviderId!)
          .eq('status', 'sent')
          .gte('sent_at', DateTime.now()
          .subtract(const Duration(minutes: 5))
          .toUtc()
          .toIso8601String())
          .order('sent_at', ascending: false);

      if (response.isNotEmpty) {
        for (var job in response) {
          _newJobsController.add(job);
        }
        print('📋 Loaded ${response.length} pending jobs');
      }
    } catch (e) {
      print('Error loading pending jobs: $e');
    }
  }

  /// Start periodic location updates
  void _startLocationUpdates() {
    // Update location every 30 seconds while app is open
    _locationTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      try {
        await _updateCurrentLocation();
        await _setProviderAvailability(true); // Keep provider active
      } catch (e) {
        print('Error in location update timer: $e');
      }
    });
  }

  /// Handle new job match (FIXED - no subcategories)
  Future<void> _handleNewJobMatch(Map<String, dynamic> jobMatch) async {
    try {
      print('🎯 New job match received: ${jobMatch['id']}');

      // Fetch complete booking details
      final bookingResponse = await _supabase
          .from('bookings')
          .select('''
            *,
            service_categories(name, icon_name),
            users!customer_id(full_name, phone)
          ''')
          .eq('id', jobMatch['booking_id'])
          .single();

      final jobData = {
        ...jobMatch,
        'booking': bookingResponse,
        'received_at': DateTime.now().toIso8601String(),
      };

      // Send to UI
      _newJobsController.add(jobData);

      // Show notification
      final serviceName = bookingResponse['service_categories']?['name'] ?? 'Service';
      final amount = bookingResponse['total_price']?.toStringAsFixed(0) ?? '0';

      await _notificationService.showJobNotification(
        title: 'New Job Available!',
        body: '$serviceName - N\$$amount',
        payload: jobMatch['id'].toString(),
      );

    } catch (e) {
      print('Error handling job match: $e');
    }
  }

  /// Handle job match updates
  void _handleJobMatchUpdate(Map<String, dynamic> jobMatch) {
    print('📝 Job match updated: ${jobMatch['id']} -> ${jobMatch['status']}');
    _jobUpdatesController.add(jobMatch);
  }

  /// Handle booking updates
  void _handleBookingUpdate(Map<String, dynamic> booking) {
    print('📋 Booking updated: ${booking['id']} -> ${booking['status']}');
    _jobUpdatesController.add({
      'type': 'booking_update',
      'booking': booking,
    });
  }

  /// Accept a job
  Future<Map<String, dynamic>> acceptJob(String jobMatchId) async {
    try {
      print('🤝 Accepting job: $jobMatchId');

      // Update job match status
      final updateResponse = await _supabase
          .from('job_matches')
          .update({
        'status': 'accepted',
        'responded_at': DateTime.now().toUtc().toIso8601String(),
        'response_time_seconds': _calculateResponseTime(),
      })
          .eq('id', jobMatchId)
          .eq('provider_id', _currentProviderId!)
          .eq('status', 'sent');

      if (updateResponse.isEmpty) {
        return {
          'success': false,
          'error': 'Update failed',
          'message': 'Job no longer available'
        };
      }

      // Get booking ID
      final jobMatch = await _supabase
          .from('job_matches')
          .select('booking_id')
          .eq('id', jobMatchId)
          .single();

      // Update booking
      await _supabase
          .from('bookings')
          .update({
        'status': 'accepted',
        'provider_id': _currentProviderId,
        'accepted_at': DateTime.now().toUtc().toIso8601String(),
      })
          .eq('id', jobMatch['booking_id']);

      // Get updated booking details
      final booking = await _supabase
          .from('bookings')
          .select('''
            *,
            service_categories(name),
            users!customer_id(full_name, phone)
          ''')
          .eq('id', jobMatch['booking_id'])
          .single();

      return {
        'success': true,
        'booking': booking,
        'message': 'Job accepted successfully!'
      };

    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
        'message': 'Failed to accept job'
      };
    }
  }

  /// Reject a job
  Future<Map<String, dynamic>> rejectJob(String jobMatchId) async {
    try {
      print('❌ Rejecting job: $jobMatchId');

      final response = await _supabase
          .from('job_matches')
          .update({
        'status': 'rejected',
        'responded_at': DateTime.now().toUtc().toIso8601String(),
        'response_time_seconds': _calculateResponseTime(),
      })
          .eq('id', jobMatchId)
          .eq('provider_id', _currentProviderId!)
          .eq('status', 'sent');

      if (response.isEmpty) {
        return {
          'success': false,
          'error': 'Update failed',
          'message': 'Failed to reject job'
        };
      }

      return {
        'success': true,
        'message': 'Job declined'
      };

    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
        'message': 'Failed to reject job'
      };
    }
  }

  /// Get active jobs for provider
  Future<List<Map<String, dynamic>>> getActiveJobs() async {
    try {
      final response = await _supabase
          .from('bookings')
          .select('''
            *,
            service_categories(name, icon_name),
            users!customer_id(full_name, phone)
          ''')
          .eq('provider_id', _currentProviderId!)
          .inFilter('status', ['accepted', 'enroute', 'arrived', 'in_progress'])
          .order('scheduled_time', ascending: true);

      return response;
    } catch (e) {
      print('Error getting active jobs: $e');
      return [];
    }
  }

  /// Get job history
  Future<List<Map<String, dynamic>>> getJobHistory({
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      final response = await _supabase
          .from('bookings')
          .select('''
            *,
            service_categories(name),
            users!customer_id(full_name),
            reviews(rating, comment)
          ''')
          .eq('provider_id', _currentProviderId!)
          .eq('status', 'completed')
          .order('completed_at', ascending: false)
          .range(offset, offset + limit - 1);

      return response;
    } catch (e) {
      print('Error getting job history: $e');
      return [];
    }
  }

  /// Update job status
  Future<bool> updateJobStatus({
    required String bookingId,
    required String status,
    String? notes,
  }) async {
    try {
      final updateData = {
        'status': status,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      if (notes != null && notes.isNotEmpty) {
        updateData['provider_notes'] = notes;
      }

      if (status == 'completed') {
        updateData['completed_at'] = DateTime.now().toUtc().toIso8601String();
      }

      final response = await _supabase
          .from('bookings')
          .update(updateData)
          .eq('id', bookingId)
          .eq('provider_id', _currentProviderId!);

      return response.isNotEmpty;
    } catch (e) {
      print('Error updating job status: $e');
      return false;
    }
  }

  /// Calculate response time
  int _calculateResponseTime() {
    return 60; // Default 60 seconds
  }

  /// Cleanup
  Future<void> dispose() async {
    print('🛑 Disposing job matching service');

    // Cancel subscriptions
    await _jobMatchesSubscription?.cancel();
    await _bookingsSubscription?.cancel();

    // Cancel timers
    _locationTimer?.cancel();

    // Mark provider as unavailable
    if (_currentProviderId != null) {
      await _setProviderAvailability(false);
    }

    // Close streams
    _newJobsController.close();
    _jobUpdatesController.close();

    // Reset state
    _isActive = false;
    _currentProviderId = null;
    _currentLocation = null;
  }
}