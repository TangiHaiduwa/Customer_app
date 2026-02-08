// lib/screens/customer/job_matching_status_screen.dart
import 'dart:async'; // ADD THIS IMPORT
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class JobMatchingStatusScreen extends StatefulWidget {
  final String bookingId;

  const JobMatchingStatusScreen({
    super.key,
    required this.bookingId,
  });

  @override
  State<JobMatchingStatusScreen> createState() => _JobMatchingStatusScreenState();
}

class _JobMatchingStatusScreenState extends State<JobMatchingStatusScreen> {
  final _supabase = Supabase.instance.client;
  Map<String, dynamic>? _booking;
  List<Map<String, dynamic>> _jobMatches = [];
  bool _isLoading = true;
  bool _hasProviderAccepted = false;
  Map<String, dynamic>? _acceptedProvider;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _startPolling();
  }

  Future<void> _loadInitialData() async {
    try {
      // Load booking details
      final bookingResponse = await _supabase
          .from('bookings')
          .select('''
            *,
            service_categories(name, base_price)
          ''')
          .eq('id', widget.bookingId)
          .single();

      // Load job matches for this booking
      final matchesResponse = await _supabase
          .from('job_matches')
          .select('''
            *,
            service_providers!provider_id(
              *,
              users!id(full_name, avatar_url, phone)
            )
          ''')
          .eq('booking_id', widget.bookingId);

      setState(() {
        _booking = bookingResponse;
        _jobMatches = List<Map<String, dynamic>>.from(matchesResponse);
        _checkForAcceptedProvider();
        _isLoading = false;
      });
    } catch (error) {
      print('Error loading initial data: $error');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _startPolling() {
    // Poll every 5 seconds for updates
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _checkForUpdates();
    });
  }

  Future<void> _checkForUpdates() async {
    try {
      // Check for booking updates
      final bookingResponse = await _supabase
          .from('bookings')
          .select('status, provider_id')
          .eq('id', widget.bookingId)
          .single();

      // If booking was updated
      if (bookingResponse['status'] != _booking?['status'] ||
          bookingResponse['provider_id'] != _booking?['provider_id']) {
        await _loadInitialData(); // Reload all data
      }

      // Check for new job matches - SIMPLIFIED
      final matchesResponse = await _supabase
          .from('job_matches')
          .select()
          .eq('booking_id', widget.bookingId);

      if (matchesResponse.length != _jobMatches.length) {
        await _loadInitialData(); // Reload all data
      }
    } catch (error) {
      print('Error checking updates: $error');
    }
  }

  void _checkForAcceptedProvider() {
    // Check if any job match is accepted
    for (var match in _jobMatches) {
      if (match['status'] == 'accepted') {
        setState(() {
          _hasProviderAccepted = true;
          _acceptedProvider = match['service_providers']?['users'];
        });
        return;
      }
    }

    // Also check if booking has a provider_id (accepted)
    if (_booking?['provider_id'] != null && _booking?['status'] == 'accepted') {
      setState(() {
        _hasProviderAccepted = true;
        _findAcceptedProvider(_booking!['provider_id'] as String);
      });
    }
  }

  void _findAcceptedProvider(String providerId) {
    for (var match in _jobMatches) {
      if (match['provider_id'] == providerId) {
        setState(() {
          _acceptedProvider = match['service_providers']?['users'];
        });
        return;
      }
    }
  }

  Widget _buildLoadingScreen() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            color: Color(0xFF0A5C36),
          ),
          SizedBox(height: 16),
          Text(
            'Creating your booking...',
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFF4A5568),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchingScreen() {
    final serviceName = _booking?['service_categories']?['name'] ?? 'Service';

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.search_rounded,
              size: 80,
              color: const Color(0xFF0A5C36).withOpacity(0.2),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 2 * 3.14159),
              duration: const Duration(seconds: 2),
              builder: (context, value, child) {
                return Transform.rotate(
                  angle: value,
                  child: child,
                );
              },
              child: Icon(
                Icons.autorenew_rounded,
                size: 40,
                color: const Color(0xFF0A5C36),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const Text(
          'Finding Available Professionals',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2D3748),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'We\'re searching for $serviceName providers near you',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: const Color(0xFF718096).withOpacity(0.8),
          ),
        ),
        const SizedBox(height: 24),

        // Animated progress indicator
        SizedBox(
          width: 200,
          child: LinearProgressIndicator(
            backgroundColor: const Color(0xFFE2E8F0),
            color: const Color(0xFF0A5C36),
            minHeight: 4,
            borderRadius: BorderRadius.circular(2),
          ),
        ),

        const SizedBox(height: 16),
        Text(
          '${_jobMatches.length} providers notified',
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFF718096),
          ),
        ),

        const SizedBox(height: 40),

        // Trust indicators
        Container(
          padding: const EdgeInsets.all(20),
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
                children: [
                  Icon(
                    Icons.verified_rounded,
                    color: const Color(0xFF0A5C36),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'All providers are verified and background-checked',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.lock_rounded,
                    color: const Color(0xFF0A5C36),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Payment is secured until you confirm satisfaction',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.support_agent_rounded,
                    color: const Color(0xFF0A5C36),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      '24/7 customer support available',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Manual refresh button
        TextButton.icon(
          onPressed: _loadInitialData,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('Check for updates'),
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF0A5C36),
          ),
        ),
      ],
    );
  }

  Widget _buildAcceptedScreen() {
    final providerName = _acceptedProvider?['full_name'] ?? 'Provider';
    final providerPhone = _acceptedProvider?['phone'] ?? '';
    final serviceName = _booking?['service_categories']?['name'] ?? 'Service';

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Success header
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9F4),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF0A5C36),
                  width: 3,
                ),
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 50,
                color: Color(0xFF0A5C36),
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              'Provider Found!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0A5C36),
              ),
            ),
            const SizedBox(height: 8),

            Text(
              '$providerName has accepted your $serviceName request',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: Color(0xFF4A5568),
              ),
            ),
            const SizedBox(height: 32),

            // Provider card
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
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: const Color(0xFFF7FAFC),
                      backgroundImage: _acceptedProvider?['avatar_url'] != null
                          ? NetworkImage(_acceptedProvider!['avatar_url'] as String)
                          : null,
                      child: _acceptedProvider?['avatar_url'] == null
                          ? const Icon(
                        Icons.person,
                        size: 36,
                        color: Color(0xFFCBD5E0),
                      )
                          : null,
                    ),
                    const SizedBox(height: 16),

                    Text(
                      providerName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3748),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Contact info
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F9FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Column(
                        children: [
                          if (providerPhone.isNotEmpty) ...[
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A5C36).withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.phone_rounded,
                                  color: Color(0xFF0A5C36),
                                  size: 20,
                                ),
                              ),
                              title: const Text(
                                'Phone Number',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF718096),
                                ),
                              ),
                              subtitle: Text(
                                providerPhone,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF2D3748),
                                ),
                              ),
                              onTap: () {
                                // Launch phone dialer
                                // launchUrl(Uri.parse('tel:$providerPhone'));
                              },
                            ),
                            const Divider(height: 16),
                          ],

                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A5C36).withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.message_rounded,
                                color: Color(0xFF0A5C36),
                                size: 20,
                              ),
                            ),
                            title: const Text(
                              'Send Message',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF718096),
                              ),
                            ),
                            subtitle: const Text(
                              'Chat with your provider',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2D3748),
                              ),
                            ),
                            onTap: () {
                              // TODO: Navigate to chat screen when implemented
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Chat feature coming soon'),
                                  backgroundColor: Color(0xFF0A5C36),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F9F4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                size: 16,
                                color: Color(0xFF0A5C36),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Next Steps',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0A5C36),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Your provider will contact you shortly to confirm details and arrival time.',
                            style: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF4A5568),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.popUntil(context, (route) => route.isFirst);
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      side: const BorderSide(color: Color(0xFF0A5C36)),
                    ),
                    child: const Text(
                      'Go to Home',
                      style: TextStyle(
                        fontSize: 16,
                        color: Color(0xFF0A5C36),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      // Navigate back to home (booking will be in bookings list)
                      Navigator.popUntil(context, (route) => route.isFirst);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A5C36),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'View Booking',
                      style: TextStyle(
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoMatchScreen() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.search_off_rounded,
          size: 80,
          color: Colors.grey[400],
        ),
        const SizedBox(height: 24),
        const Text(
          'No Providers Available',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2D3748),
          ),
        ),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            'Sorry, we couldn\'t find available providers for your request at this time.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF718096),
            ),
          ),
        ),
        const SizedBox(height: 32),
        Column(
          children: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A5C36),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Try Again'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                Navigator.popUntil(context, (route) => route.isFirst);
              },
              child: const Text('Return to Home'),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finding Help'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadInitialData,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? _buildLoadingScreen()
          : _hasProviderAccepted
          ? _buildAcceptedScreen()
          : (_booking?['status'] == 'cancelled' || _booking?['status'] == 'rejected')
          ? _buildNoMatchScreen()
          : _buildSearchingScreen(),
    );
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }
}