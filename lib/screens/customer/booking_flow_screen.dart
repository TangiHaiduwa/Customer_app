// lib/screens/customer/booking_flow_screen.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:handl_2/services/location_service.dart'; // ADD THIS
import 'package:handl_2/utils/permission_dialogs.dart'; // ADD THIS

class BookingFlowScreen extends StatefulWidget {
  final String providerId;
  final String categoryId;
  final String? initialCategoryName;

  const BookingFlowScreen({
    super.key,
    required this.providerId,
    required this.categoryId,
    this.initialCategoryName,
  });

  @override
  State<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends State<BookingFlowScreen> {
  final _supabase = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();
  final _locationService = LocationService(); // ADD THIS

  // Form controllers
  final _serviceDescriptionController = TextEditingController();
  final _locationAddressController = TextEditingController();
  final _customerNotesController = TextEditingController();
  final _phoneController = TextEditingController();

  // State
  Map<String, dynamic>? _provider;
  Map<String, dynamic>? _category;
  List<Map<String, dynamic>> _subcategories = [];
  Map<String, dynamic>? _selectedSubcategory;

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  bool _isUrgent = false;
  bool _isRecurring = false;

  int _currentStep = 0;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isGettingLocation = false; // ADD THIS
  double _totalPrice = 0.0;

  // Trust indicators
  final List<String> _trustPoints = [
    'Verified & background-checked provider',
    'Secure payment held until job completion',
    '24/7 customer support',
    'Satisfaction guarantee',
    'Local professional with reviews'
  ];

  @override
  void initState() {
    super.initState();
    _loadBookingData();
    _loadUserProfile();
  }

  Future<void> _loadBookingData() async {
    try {
      // Load provider details
      final providerResponse = await _supabase
          .from('service_providers')
          .select('''
            *,
            users!id(
              id,
              full_name,
              avatar_url,
              phone,
              location_address,
              latitude,
              longitude
            )
          ''')
          .eq('id', widget.providerId)
          .single();

      // Load category details
      final categoryResponse = await _supabase
          .from('service_categories')
          .select()
          .eq('id', widget.categoryId)
          .single();

      // Load available subcategories for this category
      final subcategoriesResponse = await _supabase
          .from('service_subcategories')
          .select()
          .eq('category_id', widget.categoryId)
          .eq('is_active', true)
          .order('name');

      setState(() {
        _provider = providerResponse;
        _category = categoryResponse;
        _subcategories = (subcategoriesResponse as List).cast<Map<String, dynamic>>();
        if (_subcategories.isNotEmpty) {
          _selectedSubcategory = _subcategories.first;
        }
        _isLoading = false;
      });

      // Calculate initial price
      _calculateTotalPrice();
    } catch (error) {
      print('Error loading booking data: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to load booking details. Please try again.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      Navigator.pop(context);
    }
  }

  Future<void> _loadUserProfile() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final userProfile = await _supabase
            .from('users')
            .select('phone, location_address')
            .eq('id', user.id)
            .single();

        if (userProfile != null) {
          if (userProfile['phone'] != null) {
            _phoneController.text = userProfile['phone'] as String;
          }
          if (userProfile['location_address'] != null) {
            _locationAddressController.text = userProfile['location_address'] as String;
          } else {
            // Try to get current location if no saved address
            _getCurrentLocationAddress();
          }
        } else {
          // If no profile, try to get location
          _getCurrentLocationAddress();
        }
      }
    } catch (error) {
      print('Error loading user profile: $error');
      // Still try to get location
      _getCurrentLocationAddress();
    }
  }

  // NEW: Method to get current location address
  Future<void> _getCurrentLocationAddress({bool showDialogFirst = false}) async {
    if (showDialogFirst) {
      final shouldAsk = await showLocationPermissionDialog(context, isFirstTime: true);
      if (!shouldAsk) return;
    }

    setState(() {
      _isGettingLocation = true;
    });

    try {
      // Get current address using location service
      final address = await _locationService.getCurrentAddress();

      if (address != null && mounted) {
        setState(() {
          _locationAddressController.text = address;
        });

        // Save address to user profile
        await _saveAddressToProfile(address);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Location updated successfully'),
            backgroundColor: const Color(0xFF0A5C36),
            duration: const Duration(seconds: 2),
          ),
        );
      } else if (mounted) {
        // If we couldn't get location, check why
        final hasPermission = await _locationService.isLocationPermissionGranted();
        if (!hasPermission) {
          showLocationErrorSnackBar(context, 'Location permission is required to get your current address.');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unable to get current location. Please enter address manually.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      print('Error getting location address: $e');

      // Show user-friendly error message
      if (mounted) {
        final errorMessage = _getLocationErrorMessage(e);
        showLocationErrorSnackBar(context, errorMessage);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGettingLocation = false;
        });
      }
    }
  }

  String _getLocationErrorMessage(Object error) {
    final errorString = error.toString();
    if (errorString.contains('permission denied') ||
        errorString.contains('User denied') ||
        errorString.contains('PERMISSION_DENIED')) {
      return 'Location permission denied. Please enable location in settings.';
    } else if (errorString.contains('services are disabled') ||
        errorString.contains('SERVICE_DISABLED')) {
      return 'Location services are disabled. Please enable GPS on your device.';
    } else if (errorString.contains('timeout') ||
        errorString.contains('TIMEOUT')) {
      return 'Location request timed out. Please try again.';
    } else if (errorString.contains('network') ||
        errorString.contains('NETWORK')) {
      return 'Network error. Please check your internet connection.';
    } else {
      return 'Unable to get current location. Please enter address manually.';
    }
  }

  Future<void> _saveAddressToProfile(String address) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        await _supabase
            .from('users')
            .update({'location_address': address})
            .eq('id', user.id);
        print('Address saved to profile: $address');
      }
    } catch (e) {
      print('Error saving address to profile: $e');
    }
  }

  void _calculateTotalPrice() {
    if (_category == null) return;

    double basePrice = (_category!['base_price'] as num?)?.toDouble() ?? 0.0;

    // Apply subcategory multiplier if available
    if (_selectedSubcategory != null) {
      final multiplier = (_selectedSubcategory!['base_price_multiplier'] as num?)?.toDouble() ?? 1.0;
      basePrice = basePrice * multiplier;
    }

    double urgencyFee = _isUrgent ? basePrice * 0.2 : 0.0; // 20% urgency fee
    double platformFee = basePrice * 0.15; // 15% platform fee

    setState(() {
      _totalPrice = basePrice + urgencyFee + platformFee;
    });
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();
    final firstDate = now;
    final lastDate = now.add(const Duration(days: 90));

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF0A5C36),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF2D3748),
            ),
            dialogBackgroundColor: Colors.white,
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      setState(() {
        _selectedDate = pickedDate;
      });
      await _selectTime();
    }
  }

  Future<void> _selectTime() async {
    final now = TimeOfDay.now();
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: now,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF0A5C36),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF2D3748),
            ),
            dialogBackgroundColor: Colors.white,
          ),
          child: child!,
        );
      },
    );

    if (pickedTime != null) {
      setState(() {
        _selectedTime = pickedTime;
      });
    }
  }

  bool _validateStep(int step) {
    switch (step) {
      case 0:
        return _serviceDescriptionController.text.trim().isNotEmpty &&
            _selectedSubcategory != null;
      case 1:
        return _selectedDate != null && _selectedTime != null;
      case 2:
        return _locationAddressController.text.trim().isNotEmpty &&
            _phoneController.text.trim().isNotEmpty;
      default:
        return true;
    }
  }

  void _nextStep() {
    if (_validateStep(_currentStep)) {
      if (_currentStep < 3) {
        setState(() {
          _currentStep++;
        });
      } else {
        _submitBooking();
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_getValidationMessage(_currentStep)),
          backgroundColor: const Color(0xFF0A5C36),
        ),
      );
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
    }
  }

  String _getValidationMessage(int step) {
    switch (step) {
      case 0:
        return 'Please describe your service and select a subcategory';
      case 1:
        return 'Please select date and time';
      case 2:
        return 'Please provide location and contact number';
      default:
        return 'Please complete all fields';
    }
  }

  Future<void> _submitBooking() async {
    if (!_validateStep(2)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please complete all required fields'),
          backgroundColor: Color(0xFF0A5C36),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final user = _supabase.auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      // Calculate scheduled time
      final scheduledDateTime = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        _selectedTime!.hour,
        _selectedTime!.minute,
      );

      // Try to get coordinates for the address
      double? latitude;
      double? longitude;

      try {
        // Get current coordinates if available
        final coords = await _locationService.getCoordinates();
        if (coords != null) {
          latitude = coords.lat;
          longitude = coords.lng;
        }
      } catch (e) {
        print('Error getting coordinates: $e');
        // Coordinates are optional, so we can continue without them
      }

      // Create booking WITH subcategory_id
      final bookingData = {
        'customer_id': user.id,
        'provider_id': widget.providerId,
        'category_id': widget.categoryId,
        'subcategory_id': _selectedSubcategory?['id'], // Store subcategory ID
        'subcategory': _selectedSubcategory?['name'] ?? 'General',
        'description': _serviceDescriptionController.text.trim(),
        'location_address': _locationAddressController.text.trim(),
        'latitude': latitude, // ADD THIS
        'longitude': longitude, // ADD THIS
        'customer_phone': _phoneController.text.trim(),
        'scheduled_time': scheduledDateTime.toUtc().toIso8601String(),
        'is_urgent': _isUrgent,
        'is_recurring': _isRecurring,
        'total_price': _totalPrice,
        'customer_notes': _customerNotesController.text.trim(),
        'status': 'pending',
        'commission_percentage': 15.00,
      };

      final response = await _supabase
          .from('bookings')
          .insert(bookingData)
          .select()
          .single();

      // Show success dialog
      await _showBookingConfirmation(response);

    } catch (error) {
      print('Error creating booking: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to create booking: ${error.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _showBookingConfirmation(Map<String, dynamic> booking) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Column(
          children: [
            Icon(
              Icons.check_circle_rounded,
              size: 64,
              color: Color(0xFF0A5C36),
            ),
            SizedBox(height: 16),
            Text(
              'Booking Confirmed!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2D3748),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Your service has been scheduled successfully',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: const Color(0xFF718096).withOpacity(0.8),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9F4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF0A5C36).withOpacity(0.2),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Booking ID:',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF718096),
                        ),
                      ),
                      Text(
                        booking['id'].toString().substring(0, 8),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Service Type:',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF718096),
                        ),
                      ),
                      Text(
                        booking['subcategory'] ?? 'Service',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Scheduled:',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF718096),
                        ),
                      ),
                      Text(
                        DateFormat('MMM d, h:mm a').format(
                          DateTime.parse(booking['scheduled_time']).toLocal(),
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total:',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF718096),
                        ),
                      ),
                      Text(
                        'N\$${(booking['total_price'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0A5C36),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Go back to home
              Navigator.pop(context); // Go back from booking flow
            },
            child: const Text(
              'Go to Dashboard',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0A5C36),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Go back to home
              Navigator.pop(context); // Go back from booking flow
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A5C36),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('View Booking Details'),
          ),
        ],
      ),
    );
  }

  Widget _buildProviderInfo() {
    if (_provider == null) return Container();

    final userData = _provider!['users'] as Map<String, dynamic>?;
    final providerName = userData?['full_name'] ?? 'Provider';
    final rating = _provider!['average_rating'] as num? ?? 0;
    final completedJobs = _provider!['completed_jobs'] as int? ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: const Color(0xFFF7FAFC),
            backgroundImage: userData?['avatar_url'] != null
                ? NetworkImage(userData!['avatar_url'] as String)
                : null,
            child: userData?['avatar_url'] == null
                ? const Icon(Icons.person, color: Color(0xFFCBD5E0), size: 28)
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  providerName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3748),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.star_rate_rounded,
                      size: 16,
                      color: rating > 0
                          ? const Color(0xFFFFB74D)
                          : const Color(0xFFCBD5E0),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      rating > 0 ? rating.toStringAsFixed(1) : 'No rating',
                      style: TextStyle(
                        fontSize: 14,
                        color: rating > 0
                            ? const Color(0xFF2D3748)
                            : const Color(0xFFCBD5E0),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.work_history_rounded,
                      size: 16,
                      color: const Color(0xFF718096),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$completedJobs jobs',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF718096),
                      ),
                    ),
                  ],
                ),
                if (_provider!['business_name'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _provider!['business_name'] as String,
                    style: TextStyle(
                      fontSize: 14,
                      color: const Color(0xFF718096).withOpacity(0.8),
                    ),
                  ),
                ],
                // NEW: Show if provider offers this specific subcategory
                if (_selectedSubcategory != null && _provider != null)
                  FutureBuilder<bool>(
                    future: _checkProviderOffersSubcategory(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const SizedBox.shrink();
                      }
                      if (snapshot.data == true) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: 14,
                                color: const Color(0xFF0A5C36),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Offers ${_selectedSubcategory!['name']}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF0A5C36),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F9F4),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFF0A5C36).withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Text(
              _category?['name'] ?? 'Service',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0A5C36),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _checkProviderOffersSubcategory() async {
    if (_selectedSubcategory == null || _provider == null) return false;

    try {
      final response = await _supabase
          .from('provider_subcategory_services')
          .select('id')
          .eq('provider_id', widget.providerId)
          .eq('subcategory_id', _selectedSubcategory!['id'])
          .eq('is_active', true)
          .maybeSingle();

      return response != null;
    } catch (e) {
      print('Error checking provider subcategory: $e');
      return false;
    }
  }

  Widget _buildStepIndicator() {
    final steps = ['Details', 'Schedule', 'Location', 'Confirm'];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: steps.asMap().entries.map((entry) {
          final index = entry.key;
          final label = entry.value;

          final isActive = index == _currentStep;
          final isCompleted = index < _currentStep;

          return Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: index == 0
                              ? Colors.transparent
                              : (isCompleted || index <= _currentStep)
                              ? const Color(0xFF0A5C36)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                    ),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isActive || isCompleted
                            ? const Color(0xFF0A5C36)
                            : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isActive || isCompleted
                              ? const Color(0xFF0A5C36)
                              : const Color(0xFFE2E8F0),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: isCompleted
                            ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        )
                            : Text(
                          (index + 1).toString(),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isActive
                                ? Colors.white
                                : const Color(0xFFCBD5E0),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: index == steps.length - 1
                              ? Colors.transparent
                              : (isCompleted || index < _currentStep)
                              ? const Color(0xFF0A5C36)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isActive || isCompleted
                        ? const Color(0xFF0A5C36)
                        : const Color(0xFFCBD5E0),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildServiceDetailsStep();
      case 1:
        return _buildScheduleStep();
      case 2:
        return _buildLocationStep();
      case 3:
        return _buildConfirmationStep();
      default:
        return Container();
    }
  }

  Widget _buildServiceDetailsStep() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Service Details',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tell us what you need help with',
            style: TextStyle(
              fontSize: 16,
              color: const Color(0xFF718096).withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 24),

          // Subcategory Selection
          if (_subcategories.isNotEmpty) ...[
            const Text(
              'Select Service Type',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D3748),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose the specific service you need',
              style: TextStyle(
                fontSize: 14,
                color: const Color(0xFF718096).withOpacity(0.8),
              ),
            ),
            const SizedBox(height: 12),

            // Display subcategories with price information
            Column(
              children: _subcategories.map((subcat) {
                final isSelected = _selectedSubcategory?['id'] == subcat['id'];
                final multiplier = (subcat['base_price_multiplier'] as num?)?.toDouble() ?? 1.0;
                final basePrice = (_category?['base_price'] as num?)?.toDouble() ?? 0.0;
                final subcategoryPrice = basePrice * multiplier;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: isSelected ? 2 : 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: isSelected
                          ? const Color(0xFF0A5C36)
                          : const Color(0xFFE2E8F0),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _selectedSubcategory = subcat;
                      });
                      _calculateTotalPrice();
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF0A5C36).withOpacity(0.1)
                                  : const Color(0xFFF8F9FA),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
                              color: isSelected ? const Color(0xFF0A5C36) : const Color(0xFFCBD5E0),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  subcat['name'] as String,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? const Color(0xFF0A5C36)
                                        : const Color(0xFF2D3748),
                                  ),
                                ),
                                if (subcat['description'] != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    subcat['description'] as String,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: const Color(0xFF718096).withOpacity(0.8),
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'N\$${subcategoryPrice.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0A5C36),
                                ),
                              ),
                              if (multiplier != 1.0)
                                Text(
                                  '${(multiplier * 100).toStringAsFixed(0)}% of base',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF718096),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
          ],

          // Service Description
          const Text(
            'Describe what you need',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _serviceDescriptionController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Describe the service in detail...\nExample: Need deep cleaning for 2-bedroom apartment',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(16),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please describe the service';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),

          // Additional Notes
          const Text(
            'Additional Notes (Optional)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _customerNotesController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Any special instructions or requirements...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleStep() {
    final hasDate = _selectedDate != null;
    final hasTime = _selectedTime != null;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Schedule Service',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose when you\'d like the service',
            style: TextStyle(
              fontSize: 16,
              color: const Color(0xFF718096).withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 32),

          // Date Selection Card
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: const Color(0xFFE2E8F0).withOpacity(0.5),
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A5C36).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.calendar_today_rounded,
                        color: Color(0xFF0A5C36),
                        size: 24,
                      ),
                    ),
                    title: const Text(
                      'Select Date & Time',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                    subtitle: Text(
                      hasDate && hasTime
                          ? DateFormat('EEE, MMM d, yyyy • h:mm a').format(
                        DateTime(
                          _selectedDate!.year,
                          _selectedDate!.month,
                          _selectedDate!.day,
                          _selectedTime!.hour,
                          _selectedTime!.minute,
                        ),
                      )
                          : 'Not selected yet',
                      style: TextStyle(
                        fontSize: 14,
                        color: hasDate && hasTime
                            ? const Color(0xFF2D3748)
                            : const Color(0xFFA0AEC0),
                      ),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFFCBD5E0),
                    ),
                    onTap: _selectDate,
                  ),
                  const SizedBox(height: 16),
                  Divider(
                    color: const Color(0xFFE2E8F0).withOpacity(0.5),
                    height: 1,
                  ),
                  const SizedBox(height: 16),

                  // Urgent Service Toggle
                  SwitchListTile.adaptive(
                    title: const Text(
                      'This is urgent',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                    subtitle: const Text(
                      'Get prioritized service (+20% fee)',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF718096),
                      ),
                    ),
                    value: _isUrgent,
                    onChanged: (value) {
                      setState(() {
                        _isUrgent = value;
                      });
                      _calculateTotalPrice();
                    },
                    activeColor: const Color(0xFF0A5C36),
                    contentPadding: EdgeInsets.zero,
                  ),

                  // Recurring Service Toggle
                  SwitchListTile.adaptive(
                    title: const Text(
                      'Recurring service',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                    subtitle: const Text(
                      'Schedule this service weekly/monthly',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF718096),
                      ),
                    ),
                    value: _isRecurring,
                    onChanged: (value) {
                      setState(() {
                        _isRecurring = value;
                      });
                    },
                    activeColor: const Color(0xFF0A5C36),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 32),

          // Provider Availability Note
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F9F4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF0A5C36).withOpacity(0.2),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFF0A5C36),
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Provider availability is usually confirmed within 1 hour. We\'ll notify you if there are any scheduling conflicts.',
                    style: TextStyle(
                      fontSize: 14,
                      color: const Color(0xFF2D3748).withOpacity(0.8),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationStep() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Service Location',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Where should the provider come?',
            style: TextStyle(
              fontSize: 16,
              color: const Color(0xFF718096).withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 32),

          // Address Input with "Use My Location" button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Service Address',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D3748),
                ),
              ),
              if (!_isGettingLocation)
                TextButton.icon(
                  onPressed: () => _getCurrentLocationAddress(showDialogFirst: true),
                  icon: const Icon(Icons.my_location_rounded, size: 16),
                  label: const Text('Use My Location'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF0A5C36),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          Stack(
            children: [
              TextFormField(
                controller: _locationAddressController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Enter full address including apartment number...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.all(16),
                  prefixIcon: const Icon(Icons.location_on_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter service address';
                  }
                  return null;
                },
              ),
              if (_isGettingLocation)
                Positioned.fill(
                  child: Container(
                    color: Colors.white.withOpacity(0.8),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF0A5C36),
                      ),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 24),

          // Contact Information
          const Text(
            'Contact Information',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: InputDecoration(
              hintText: 'Phone number for service updates',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(16),
              prefixIcon: const Icon(Icons.phone_rounded),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter phone number';
              }
              if (value.length < 10) {
                return 'Please enter a valid phone number';
              }
              return null;
            },
          ),

          const SizedBox(height: 32),

          // Location Notes
          const Text(
            'Access Instructions (Optional)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add any details about parking, building access, or special instructions',
            style: TextStyle(
              fontSize: 14,
              color: const Color(0xFF718096).withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Example: Park in visitor parking, buzz code 1234',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationStep() {
    final basePrice = (_category?['base_price'] as num?)?.toDouble() ?? 0.0;

    // Calculate actual base price with subcategory multiplier
    double actualBasePrice = basePrice;
    if (_selectedSubcategory != null) {
      final multiplier = (_selectedSubcategory!['base_price_multiplier'] as num?)?.toDouble() ?? 1.0;
      actualBasePrice = basePrice * multiplier;
    }

    final urgencyFee = _isUrgent ? actualBasePrice * 0.2 : 0.0;
    final platformFee = actualBasePrice * 0.15;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Review & Confirm',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Please review your booking details before confirming',
            style: TextStyle(
              fontSize: 16,
              color: const Color(0xFF718096).withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 32),

          // Booking Summary Card
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: const Color(0xFFE2E8F0).withOpacity(0.5),
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Booking Summary',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Service Details
                  _buildSummaryRow('Service', _category?['name'] ?? 'Service'),
                  _buildSummaryRow('Specific Service', _selectedSubcategory?['name'] ?? 'General'),
                  _buildSummaryRow('Description', _serviceDescriptionController.text),

                  const Divider(height: 32),

                  // Schedule Details
                  if (_selectedDate != null && _selectedTime != null)
                    _buildSummaryRow(
                      'Scheduled',
                      DateFormat('EEE, MMM d, yyyy • h:mm a').format(
                        DateTime(
                          _selectedDate!.year,
                          _selectedDate!.month,
                          _selectedDate!.day,
                          _selectedTime!.hour,
                          _selectedTime!.minute,
                        ),
                      ),
                    ),
                  _buildSummaryRow('Urgent Service', _isUrgent ? 'Yes (+20%)' : 'No'),
                  _buildSummaryRow('Recurring', _isRecurring ? 'Yes' : 'No'),

                  const Divider(height: 32),

                  // Location Details
                  _buildSummaryRow('Address', _locationAddressController.text),
                  _buildSummaryRow('Contact', _phoneController.text),

                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Price Breakdown
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: const Color(0xFFE2E8F0).withOpacity(0.5),
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Price Breakdown',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  const SizedBox(height: 20),

                  _buildPriceRow('Base Price', actualBasePrice),
                  if (_selectedSubcategory != null)
                    _buildPriceRow('Service Type Adjustment', actualBasePrice - basePrice),
                  if (_isUrgent)
                    _buildPriceRow('Urgency Fee', urgencyFee),
                  _buildPriceRow('Platform Fee (15%)', platformFee),

                  const Divider(height: 32),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Amount',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                      Text(
                        'N\$${_totalPrice.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0A5C36),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Trust & Safety Section
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.shield_rounded,
                      color: Color(0xFF0A5C36),
                      size: 24,
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Your Trust & Safety',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _trustPoints.map((point) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 20,
                            color: Color(0xFF0A5C36),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              point,
                              style: TextStyle(
                                fontSize: 14,
                                color: const Color(0xFF718096).withOpacity(0.8),
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Payment is securely held and only released to the provider after you confirm satisfactory completion of the service.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF718096),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF718096).withOpacity(0.8),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF2D3748),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceRow(String label, double amount) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: const Color(0xFF718096).withOpacity(0.8),
            ),
          ),
          Text(
            'N\$${amount.toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xFF2D3748),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Book Service'),
          centerTitle: true,
        ),
        body: const Center(
          child: CircularProgressIndicator(
            color: Color(0xFF0A5C36),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Book Service'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF2D3748),
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            // Provider Info Card
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: _buildProviderInfo(),
            ),

            // Step Indicator
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildStepIndicator(),
            ),

            // Step Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: _buildStepContent(),
              ),
            ),

            // Action Buttons
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(
                    color: const Color(0xFFE2E8F0).withOpacity(0.5),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  if (_currentStep > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _previousStep,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        child: const Text(
                          'Back',
                          style: TextStyle(
                            fontSize: 16,
                            color: Color(0xFF718096),
                          ),
                        ),
                      ),
                    ),
                  if (_currentStep > 0) const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _nextStep,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0A5C36),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                          : Text(
                        _currentStep == 3 ? 'Confirm Booking' : 'Continue',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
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

  @override
  void dispose() {
    _serviceDescriptionController.dispose();
    _locationAddressController.dispose();
    _customerNotesController.dispose();
    _phoneController.dispose();
    super.dispose();
  }
}