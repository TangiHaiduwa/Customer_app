import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:handl_2/screens/customer/categories_screen.dart';
import 'package:handl_2/screens/customer/bookings_screen.dart';
import 'package:handl_2/screens/customer/provider_search_screen.dart';
import 'package:handl_2/screens/customer/profile_screen.dart';
import 'package:handl_2/screens/customer/create_booking_screen.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  final _supabase = Supabase.instance.client;
  int _currentIndex = 0;
  List<Map<String, dynamic>> _upcomingBookings = [];
  List<Map<String, dynamic>> _nearbyProviders = [];
  List<Map<String, dynamic>> _serviceCategories = [];
  Map<String, dynamic>? _userProfile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      // Load data in parallel for better performance
      await Future.wait([
        _loadUserProfile(),
        _loadServiceCategories(),
        _loadUpcomingBookings(),
        _loadNearbyProviders(),
      ]);
    } catch (error) {
      print('Error loading initial data: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadUserProfile() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final response = await _supabase
            .from('users')
            .select()
            .eq('id', user.id)
            .single();

        setState(() {
          _userProfile = response;
        });
      }
    } catch (error) {
      print('Error loading user profile: $error');
    }
  }

  Future<void> _loadServiceCategories() async {
    try {
      final response = await _supabase
          .from('service_categories')
          .select()
          .eq('is_active', true)
          .order('name');

      setState(() {
        _serviceCategories = response;
      });
    } catch (error) {
      print('Error loading service categories: $error');
    }
  }

  Future<void> _loadUpcomingBookings() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final now = DateTime.now().toUtc().toIso8601String();

        // FIXED: Join bookings -> service_providers -> users
        final response = await _supabase
            .from('bookings')
            .select('''
              *,
              service_categories!category_id(*),
              service_providers!provider_id(
                *,
                users!id(id, full_name, avatar_url)
              )
            ''')
            .eq('customer_id', user.id)
            .or('status.eq.pending,status.eq.accepted,status.eq.enroute,status.eq.arrived,status.eq.in_progress')
            .gt('scheduled_time', now)
            .order('scheduled_time', ascending: true)
            .limit(3);

        setState(() {
          _upcomingBookings = response;
        });
      }
    } catch (error) {
      print('Error loading upcoming bookings: $error');
    }
  }

  Future<void> _loadNearbyProviders() async {
    try {
      // Correct join: service_providers.id → users.id (one-to-one)
      final response = await _supabase
          .from('service_providers')
          .select('''
            *,
            users!id(*)
          ''')
          .eq('verification_status', 'verified')
          .eq('is_available', true)
          .limit(6);

      // Load provider services and skills in parallel
      final futures = response.map((provider) async {
        try {
          // Load provider services
          final servicesResponse = await _supabase
              .from('provider_services')
              .select('''
                price,
                service_categories!category_id(name, base_price, color)
              ''')
              .eq('provider_id', provider['id'])
              .eq('is_active', true);

          // Load provider skills
          final skillsResponse = await _supabase
              .from('provider_skills')
              .select('skill_name, experience_years')
              .eq('provider_id', provider['id']);

          return {
            ...provider,
            'provider_services': servicesResponse,
            'provider_skills': skillsResponse,
          };
        } catch (error) {
          print('Error loading details for provider ${provider['id']}: $error');
          return {
            ...provider,
            'provider_services': [],
            'provider_skills': [],
          };
        }
      }).toList();

      final providersWithDetails = await Future.wait(futures);

      setState(() {
        _nearbyProviders = providersWithDetails;
      });
    } catch (error) {
      print('Error loading nearby providers: $error');
    }
  }

  Future<void> _refreshData() async {
    setState(() {
      _isLoading = true;
    });

    await Future.wait([
      _loadUpcomingBookings(),
      _loadNearbyProviders(),
    ]);

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildLoadingScreen();
    }

    return Scaffold(
      body: _currentIndex == 0
          ? _buildHomeScreen()
          : _currentIndex == 1
          ? BookingsScreen()
          : _currentIndex == 2
          ? CategoriesScreen()
          : ProfileScreen(), // Use the actual ProfileScreen
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildLoadingScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(
              color: Color(0xFF0A5C36),
            ),
            const SizedBox(height: 20),
            Text(
              'Loading your dashboard...',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: const Color(0xFF4A5568),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeScreen() {
    return RefreshIndicator(
      onRefresh: _refreshData,
      color: const Color(0xFF0A5C36),
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            floating: true,
            snap: true,
            elevation: 0,
            backgroundColor: const Color(0xFFF9F9F9),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Good ${_getGreeting()},',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF718096),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _userProfile?['full_name']?.split(' ').first ?? 'Customer',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.notifications_outlined,
                    size: 22,
                    color: Color(0xFF4A5568),
                  ),
                ),
                onPressed: () {
                  // TODO: Navigate to notifications
                },
              ),
            ],
          ),

          SliverList(
            delegate: SliverChildListDelegate([
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Quick Booking Card - NEW
                    _buildQuickBookingCard(),

                    const SizedBox(height: 16),

                    // Search Card
                    _buildSearchCard(),

                    const SizedBox(height: 32),

                    // Service Categories
                    _buildServiceCategories(),

                    const SizedBox(height: 32),

                    // Upcoming Bookings
                    if (_upcomingBookings.isNotEmpty) ...[
                      _buildUpcomingBookings(),
                      const SizedBox(height: 32),
                    ],

                    // Nearby Providers
                    if (_nearbyProviders.isNotEmpty) ...[
                      _buildNearbyProviders(),
                      const SizedBox(height: 32),
                    ],

                    // Safety & Trust Section
                    _buildTrustSection(),

                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickBookingCard() {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const CreateBookingScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF0A5C36),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.add_circle_outline_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Request a Service',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Describe what you need and we\'ll find the right professional',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.9),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchCard() {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const ProviderSearchScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F9F4),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0A5C36).withOpacity(0.1),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'What service do you need?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D3748),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Find trusted local professionals for any task',
              style: TextStyle(
                fontSize: 14,
                color: const Color(0xFF718096).withOpacity(0.8),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    color: Color(0xFFA0AEC0),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Search for services or providers...',
                      style: TextStyle(
                        fontSize: 16,
                        color: const Color(0xFFA0AEC0).withOpacity(0.8),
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

  Widget _buildServiceCategories() {
    if (_serviceCategories.isEmpty) return Container();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Services We Offer',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2D3748),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Trusted professionals for your needs',
          style: TextStyle(
            fontSize: 14,
            color: const Color(0xFF718096).withOpacity(0.8),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 120,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _serviceCategories.length,
            itemBuilder: (context, index) {
              final category = _serviceCategories[index];
              return GestureDetector(
                onTap: () {
                  // Navigate to ProviderSearchScreen with the selected category
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ProviderSearchScreen(
                        initialCategoryId: category['id'] as String,
                        initialCategoryName: category['name'] as String,
                      ),
                    ),
                  );
                },
                child: Container(
                  width: 120,
                  margin: EdgeInsets.only(
                    right: index == _serviceCategories.length - 1 ? 0 : 12,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFE2E8F0),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _getColorFromHex(category['color'] ?? '#0A5C36').withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _getIconForCategory(category['icon_name'] as String?),
                            color: _getColorFromHex(category['color'] ?? '#0A5C36'),
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          category['name'] as String,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2D3748),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'From N\$${category['base_price']}',
                          style: TextStyle(
                            fontSize: 12,
                            color: const Color(0xFF718096).withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildUpcomingBookings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Upcoming Bookings',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D3748),
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _currentIndex = 1;
                });
              },
              child: const Text('View All'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Your scheduled services',
          style: TextStyle(
            fontSize: 14,
            color: const Color(0xFF718096).withOpacity(0.8),
          ),
        ),
        const SizedBox(height: 16),
        Column(
          children: _upcomingBookings.map((booking) {
            return _buildBookingCard(booking);
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> booking) {
    final serviceCategory = booking['service_categories'] as Map<String, dynamic>?;
    final serviceProvider = booking['service_providers'] as Map<String, dynamic>?;
    final providerUser = serviceProvider?['users'] as Map<String, dynamic>?;
    final providerName = providerUser?['full_name'] ?? 'TBA';
    final status = booking['status'] as String? ?? 'pending';

    Color statusColor;
    String statusText;

    switch (status) {
      case 'accepted':
        statusColor = const Color(0xFF0A5C36);
        statusText = 'Confirmed';
        break;
      case 'in_progress':
        statusColor = const Color(0xFF1E88E5);
        statusText = 'In Progress';
        break;
      case 'enroute':
        statusColor = const Color(0xFFFF9800);
        statusText = 'On The Way';
        break;
      case 'arrived':
        statusColor = const Color(0xFF20C997);
        statusText = 'Arrived';
        break;
      default:
        statusColor = const Color(0xFF718096);
        statusText = status;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: _getColorFromHex(serviceCategory?['color'] ?? '#0A5C36').withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getIconForCategory(serviceCategory?['icon_name'] as String?),
                    color: _getColorFromHex(serviceCategory?['color'] ?? '#0A5C36'),
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        serviceCategory?['name'] as String? ?? 'Service',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Provider: $providerName',
                        style: TextStyle(
                          fontSize: 14,
                          color: const Color(0xFF718096).withOpacity(0.8),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: statusColor,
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
            const SizedBox(height: 12),
            Divider(
              color: const Color(0xFFE2E8F0).withOpacity(0.5),
              height: 1,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Scheduled',
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF718096).withOpacity(0.8),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDateTime(booking['scheduled_time'] as String?),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Price',
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF718096).withOpacity(0.8),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'N\$${booking['total_price']}',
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
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {
                  // TODO: View booking details
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF0A5C36)),
                  foregroundColor: const Color(0xFF0A5C36),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('View Details'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNearbyProviders() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Recommended Providers',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D3748),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ProviderSearchScreen(),
                  ),
                );
              },
              child: const Text('View All'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Top-rated professionals near you',
          style: TextStyle(
            fontSize: 14,
            color: const Color(0xFF718096).withOpacity(0.8),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 220,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _nearbyProviders.length,
            itemBuilder: (context, index) {
              final provider = _nearbyProviders[index];
              return Container(
                width: 280,
                margin: EdgeInsets.only(
                  right: index == _nearbyProviders.length - 1 ? 0 : 12,
                ),
                child: _buildProviderCard(provider),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildProviderCard(Map<String, dynamic> provider) {
    final userData = provider['users'] as Map<String, dynamic>?;
    final services = provider['provider_services'] as List<dynamic>? ?? [];
    final skills = provider['provider_skills'] as List<dynamic>? ?? [];
    final hourlyRate = provider['hourly_rate'] as num? ?? 0;
    final rating = provider['average_rating'] as num? ?? 0;
    final completedJobs = provider['completed_jobs'] as int? ?? 0;
    final experienceYears = provider['experience_years'] as int? ?? 1;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: const Color(0xFFE2E8F0).withOpacity(0.5),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: const Color(0xFFF7FAFC),
                  backgroundImage: userData?['avatar_url'] != null
                      ? NetworkImage(userData!['avatar_url'] as String)
                      : null,
                  child: userData?['avatar_url'] == null
                      ? const Icon(Icons.person, color: Color(0xFFCBD5E0))
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userData?['full_name'] as String? ?? 'Provider',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                      if (provider['business_name'] != null)
                        Text(
                          provider['business_name'] as String,
                          style: TextStyle(
                            fontSize: 14,
                            color: const Color(0xFF718096).withOpacity(0.8),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildBadge(Icons.star_rate_rounded, rating.toStringAsFixed(1)),
                const SizedBox(width: 8),
                _buildBadge(Icons.work_history_rounded, '$completedJobs jobs'),
                const SizedBox(width: 8),
                if (hourlyRate > 0)
                  _buildBadge(Icons.attach_money_rounded, 'N\$$hourlyRate/hr'),
              ],
            ),
            const SizedBox(height: 12),
            if (skills.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: skills.map((skill) {
                  final skillName = skill['skill_name'] as String? ?? '';
                  final experience = skill['experience_years'] as int? ?? 1;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F9F4),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color(0xFF0A5C36).withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      '$skillName ($experience yrs)',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0A5C36),
                      ),
                    ),
                  );
                }).toList(),
              ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Experience',
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF718096).withOpacity(0.8),
                      ),
                    ),
                    Text(
                      '$experienceYears+ years',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                  ],
                ),
                ElevatedButton(
                  onPressed: () {
                    // Navigate to provider detail or booking
                    if (services.isNotEmpty) {
                      final firstService = services.first;
                      final category = firstService['service_categories'] as Map<String, dynamic>?;
                      if (category != null && category['id'] != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ProviderSearchScreen(
                              initialCategoryId: category['id'] as String,
                              initialCategoryName: category['name'] as String,
                            ),
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A5C36),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                  child: const Text('View Services'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: const Color(0xFF718096),
        ),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF718096),
          ),
        ),
      ],
    );
  }

  Widget _buildTrustSection() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your Trust & Safety',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Every professional on Handl is verified and insured for your peace of mind',
            style: TextStyle(
              fontSize: 14,
              color: const Color(0xFF718096).withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _buildTrustFeature(
                icon: Icons.verified_user_rounded,
                title: 'Verified Providers',
                description: 'Background-checked professionals',
              ),
              const SizedBox(width: 20),
              _buildTrustFeature(
                icon: Icons.security_rounded,
                title: 'Secure Payments',
                description: 'Protected by our guarantee',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildTrustFeature(
                icon: Icons.support_agent_rounded,
                title: '24/7 Support',
                description: 'Always here to help',
              ),
              const SizedBox(width: 20),
              _buildTrustFeature(
                icon: Icons.thumb_up_rounded,
                title: 'Quality Guaranteed',
                description: 'Or your money back',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrustFeature({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF0A5C36).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: const Color(0xFF0A5C36),
              size: 24,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: TextStyle(
              fontSize: 12,
              color: const Color(0xFF718096).withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  BottomNavigationBar _buildBottomNavigationBar() {
    return BottomNavigationBar(
      currentIndex: _currentIndex,
      onTap: (index) {
        setState(() {
          _currentIndex = index;
        });
      },
      type: BottomNavigationBarType.fixed,
      backgroundColor: Colors.white,
      selectedItemColor: const Color(0xFF0A5C36),
      unselectedItemColor: const Color(0xFFA0AEC0),
      selectedLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      unselectedLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      elevation: 0,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined),
          activeIcon: Icon(Icons.home),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.book_outlined),
          activeIcon: Icon(Icons.book),
          label: 'Bookings',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.grid_view_outlined),
          activeIcon: Icon(Icons.grid_view),
          label: 'Services',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outlined),
          activeIcon: Icon(Icons.person),
          label: 'Profile',
        ),
      ],
    );
  }

  // Helper Methods
  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Morning';
    if (hour < 17) return 'Afternoon';
    return 'Evening';
  }

  IconData _getIconForCategory(String? iconName) {
    switch (iconName) {
      case 'cleaning_services':
        return Icons.cleaning_services_rounded;
      case 'plumbing':
        return Icons.plumbing_rounded;
      case 'electrical_services':
        return Icons.electrical_services_rounded;
      case 'computer':
        return Icons.computer_rounded;
      case 'handyman':
        return Icons.handyman_rounded;
      case 'grass':
        return Icons.grass_rounded;
      default:
        return Icons.home_repair_service_rounded;
    }
  }

  Color _getColorFromHex(String hexColor) {
    hexColor = hexColor.replaceAll('#', '');
    if (hexColor.length == 6) {
      hexColor = 'FF$hexColor';
    }
    return Color(int.parse(hexColor, radix: 16));
  }

  String _formatDateTime(String? isoString) {
    if (isoString == null) return 'Not scheduled';

    try {
      final dateTime = DateTime.parse(isoString).toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final tomorrow = today.add(const Duration(days: 1));
      final bookingDate = DateTime(dateTime.year, dateTime.month, dateTime.day);

      if (bookingDate == today) {
        return 'Today, ${DateFormat('h:mm a').format(dateTime)}';
      } else if (bookingDate == tomorrow) {
        return 'Tomorrow, ${DateFormat('h:mm a').format(dateTime)}';
      } else {
        return DateFormat('MMM d, h:mm a').format(dateTime);
      }
    } catch (e) {
      return 'Invalid date';
    }
  }
}