// lib/screens/customer/create_booking_screen.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:handl_2/widgets/service_category_card.dart';
import 'package:handl_2/screens/customer/job_matching_status_screen.dart';

class CreateBookingScreen extends StatefulWidget {
  const CreateBookingScreen({super.key});

  @override
  State<CreateBookingScreen> createState() => _CreateBookingScreenState();
}

class _CreateBookingScreenState extends State<CreateBookingScreen> {
  final _supabase = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();

  String? _selectedCategoryId;
  String? _selectedSubcategory;
  String _description = '';
  bool _isUrgent = false;
  DateTime? _scheduledTime;
  Position? _currentLocation;
  bool _isSubmitting = false;

  // Service categories
  List<Map<String, dynamic>> _categories = [];
  Map<String, List<Map<String, dynamic>>> _subcategories = {};

  @override
  void initState() {
    super.initState();
    _loadCategories();
    _getCurrentLocation();
  }

  Future<void> _loadCategories() async {
    try {
      final categories = await _supabase
          .from('service_categories')
          .select('*')
          .eq('is_active', true)
          .order('name');

      final subcategories = await _supabase
          .from('service_subcategories')
          .select('*')
          .eq('is_active', true);

      // Group subcategories by category
      Map<String, List<Map<String, dynamic>>> grouped = {};
      for (var sub in subcategories) {
        final categoryId = sub['category_id'].toString();
        if (!grouped.containsKey(categoryId)) {
          grouped[categoryId] = [];
        }
        grouped[categoryId]!.add(sub);
      }

      setState(() {
        _categories = categories;
        _subcategories = grouped;
      });
    } catch (e) {
      print('Error loading categories: $e');
    }
  }

  Future<void> _getCurrentLocation() async {
    try {
      _currentLocation = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );
    } catch (e) {
      print('Error getting location: $e');
    }
  }

  Future<void> _submitBooking() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a service')),
      );
      return;
    }
    if (_currentLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to get your location')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      // Get base price from category
      final category = await _supabase
          .from('service_categories')
          .select('base_price')
          .eq('id', _selectedCategoryId!)
          .single();

      // Calculate total price
      double basePrice = (category['base_price'] ?? 0.0) as double;
      double totalPrice = basePrice;
      if (_isUrgent) totalPrice *= 1.3; // 30% premium for urgent

      // Create booking WITHOUT provider_id
      final bookingData = {
        'customer_id': user.id,
        'category_id': _selectedCategoryId,
        'subcategory': _selectedSubcategory,
        'description': _description,
        'location_address': 'Current Location',
        'latitude': _currentLocation!.latitude,
        'longitude': _currentLocation!.longitude,
        'scheduled_time': _scheduledTime?.toUtc().toIso8601String(),
        'is_urgent': _isUrgent,
        'total_price': totalPrice,
        'status': 'pending',
        'commission_percentage': 15.00,
      };

      final response = await _supabase
          .from('bookings')
          .insert(bookingData)
          .select()
          .single();

      // Navigate to matching status screen
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => JobMatchingStatusScreen(
              bookingId: response['id'] as String,
            ),
          ),
        );
      }

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error creating booking: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Book a Service'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Step 1: Choose Service
              const Text(
                '1. What service do you need?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),

              // Service categories grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.2,
                ),
                itemCount: _categories.length,
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  return ServiceCategoryCard(
                    category: category,
                    isSelected: _selectedCategoryId == category['id'],
                    onTap: () {
                      setState(() {
                        _selectedCategoryId = category['id'];
                        _selectedSubcategory = null;
                      });
                    },
                  );
                },
              ),

              // Subcategories if category selected
              if (_selectedCategoryId != null &&
                  _subcategories[_selectedCategoryId]?.isNotEmpty == true) ...[
                const SizedBox(height: 20),
                const Text(
                  'Service Type (Optional)',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _subcategories[_selectedCategoryId]!.map((sub) {
                    return ChoiceChip(
                      label: Text(sub['name']),
                      selected: _selectedSubcategory == sub['name'],
                      onSelected: (selected) {
                        setState(() {
                          _selectedSubcategory = selected ? sub['name'] : null;
                        });
                      },
                    );
                  }).toList(),
                ),
              ],

              const SizedBox(height: 24),

              // Step 2: When do you need it?
              const Text(
                '2. When do you need it?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _scheduledTime = null;
                          _isUrgent = true;
                        });
                      },
                      icon: const Icon(Icons.flash_on_rounded),
                      label: const Text('ASAP (Urgent)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _isUrgent && _scheduledTime == null
                            ? const Color(0xFF0A5C36)
                            : Colors.grey,
                        side: BorderSide(
                          color: _isUrgent && _scheduledTime == null
                              ? const Color(0xFF0A5C36)
                              : Colors.grey.shade300,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 30)),
                        );
                        if (date != null) {
                          final time = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.now(),
                          );
                          if (time != null) {
                            setState(() {
                              _scheduledTime = DateTime(
                                date.year,
                                date.month,
                                date.day,
                                time.hour,
                                time.minute,
                              );
                              _isUrgent = false;
                            });
                          }
                        }
                      },
                      icon: const Icon(Icons.calendar_today_rounded),
                      label: const Text('Schedule Later'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _scheduledTime != null
                            ? const Color(0xFF0A5C36)
                            : Colors.grey,
                        side: BorderSide(
                          color: _scheduledTime != null
                              ? const Color(0xFF0A5C36)
                              : Colors.grey.shade300,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (_scheduledTime != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Scheduled for: ${DateFormat('MMM d, yyyy • h:mm a').format(_scheduledTime!)}',
                  style: const TextStyle(color: Colors.green),
                ),
              ],

              const SizedBox(height: 24),

              // Step 3: Add details
              const Text(
                '3. Add details (optional)',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),

              TextFormField(
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Describe what you need help with...\nExample: "Kitchen sink is leaking"',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (value) => _description = value,
              ),

              const SizedBox(height: 32),

              // Submit button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitBooking,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A5C36),
                  ),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  )
                      : const Text(
                    'Find Available Providers',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Help text
              Text(
                'Providers in your area will be notified immediately. '
                    'The first available provider will accept your job.',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}