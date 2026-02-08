import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:handl_2/screens/customer/booking_flow_screen.dart';

class ProviderSearchScreen extends StatefulWidget {
  final String? initialCategoryId;
  final String? initialCategoryName;

  const ProviderSearchScreen({
    super.key,
    this.initialCategoryId,
    this.initialCategoryName,
  });

  @override
  State<ProviderSearchScreen> createState() => _ProviderSearchScreenState();
}

class _ProviderSearchScreenState extends State<ProviderSearchScreen> {
  final _supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _providers = [];
  List<Map<String, dynamic>> _filteredProviders = [];
  List<Map<String, dynamic>> _categories = [];

  String _selectedCategory = 'all';
  String _selectedSort = 'rating';
  String _selectedPriceRange = 'all';

  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);

    if (widget.initialCategoryId != null) {
      _selectedCategory = widget.initialCategoryId!;
    }

    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final categoriesResponse = await _supabase
          .from('service_categories')
          .select()
          .eq('is_active', true)
          .order('name');

      setState(() {
        _categories = (categoriesResponse as List).cast<Map<String, dynamic>>();
      });

      await _loadProviders();

      setState(() {
        _hasError = false;
        _isLoading = false;
      });
    } catch (error) {
      print('Error loading data: $error');
      setState(() {
        _hasError = true;
        _errorMessage = 'Failed to load data. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadProviders() async {
    try {
      // Build query step by step
      dynamic query = _supabase
          .from('service_providers')
          .select('''
          *,
          users!id(
            id,
            full_name,
            avatar_url,
            location_address,
            latitude,
            longitude
          )
        ''')
          .eq('verification_status', 'verified')
          .eq('is_available', true);

      // Apply category filter if not 'all'
      if (_selectedCategory != 'all') {
        // Get provider IDs who offer this category from provider_services
        final providersWithCategory = await _supabase
            .from('provider_services')
            .select('provider_id')
            .eq('category_id', _selectedCategory)
            .eq('is_active', true);

        if (providersWithCategory != null && providersWithCategory.isNotEmpty) {
          final List<String> providerIds = (providersWithCategory as List)
              .map((p) => p['provider_id'] as String)
              .toList();

          query = query.inFilter('id', providerIds);
        } else {
          // No providers for this category
          setState(() {
            _providers = [];
            _filteredProviders = [];
            _isLoading = false;
          });
          return;
        }
      }

      // Apply sorting using method chaining
      if (_selectedSort == 'rating') {
        query = query.order('average_rating', ascending: false);
      } else if (_selectedSort == 'experience') {
        query = query.order('experience_years', ascending: false);
      } else if (_selectedSort == 'jobs') {
        query = query.order('completed_jobs', ascending: false);
      } else if (_selectedSort == 'price_low') {
        query = query.order('hourly_rate', ascending: true);
      } else if (_selectedSort == 'price_high') {
        query = query.order('hourly_rate', ascending: false);
      }

      // Execute query
      final response = await query.limit(50);

      // Load additional data for each provider
      final futures = (response as List).map((provider) async {
        try {
          // Load provider services with category details
          final servicesResponse = await _supabase
              .from('provider_services')
              .select('''
              price,
              service_categories!category_id(*)
            ''')
              .eq('provider_id', provider['id'])
              .eq('is_active', true);

          // Load provider skills
          final skillsResponse = await _supabase
              .from('provider_skills')
              .select('skill_name, experience_years')
              .eq('provider_id', provider['id'])
              .limit(5);

          // Load provider reviews count
          final reviewsCount = await _supabase
              .from('reviews')
              .select()
              .eq('reviewed_id', provider['id']);

          return {
            ...provider,
            'provider_services': servicesResponse,
            'provider_skills': skillsResponse,
            'reviews_count': (reviewsCount as List).length,
          };
        } catch (error) {
          print('Error loading details for provider ${provider['id']}: $error');
          return {
            ...provider,
            'provider_services': [],
            'provider_skills': [],
            'reviews_count': 0,
          };
        }
      }).toList();

      final providersWithDetails = await Future.wait(futures);

      // Apply price range filter
      List<Map<String, dynamic>> filteredByPrice = List<Map<String, dynamic>>.from(providersWithDetails);
      if (_selectedPriceRange != 'all') {
        filteredByPrice = providersWithDetails.where((provider) {
          final hourlyRate = provider['hourly_rate'] as num? ?? 0;
          switch (_selectedPriceRange) {
            case 'low':
              return hourlyRate <= 300;
            case 'medium':
              return hourlyRate > 300 && hourlyRate <= 600;
            case 'high':
              return hourlyRate > 600;
            default:
              return true;
          }
        }).toList().cast<Map<String, dynamic>>();
      }

      setState(() {
        _providers = filteredByPrice;
        _filteredProviders = filteredByPrice;
      });

      // Apply search filter if there's a query
      if (_searchQuery.isNotEmpty) {
        _applySearchFilter(_searchQuery);
      }
    } catch (error) {
      print('Error loading providers: $error');
      throw error;
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    setState(() {
      _searchQuery = query;
    });
    _applySearchFilter(query);
  }

  void _applySearchFilter(String query) {
    if (query.isEmpty) {
      setState(() {
        _filteredProviders = List<Map<String, dynamic>>.from(_providers);
      });
      return;
    }

    final lowercaseQuery = query.toLowerCase();
    setState(() {
      _filteredProviders = _providers.where((provider) {
        final userData = provider['users'] as Map<String, dynamic>?;
        final providerName = userData?['full_name'] as String? ?? '';
        final businessName = provider['business_name'] as String? ?? '';
        final bio = provider['bio'] as String? ?? '';
        final skills = provider['provider_skills'] as List<dynamic>? ?? [];

        return providerName.toLowerCase().contains(lowercaseQuery) ||
            businessName.toLowerCase().contains(lowercaseQuery) ||
            bio.toLowerCase().contains(lowercaseQuery) ||
            skills.any((skill) =>
                (skill['skill_name'] as String? ?? '').toLowerCase().contains(lowercaseQuery)
            );
      }).toList().cast<Map<String, dynamic>>();
    });
  }

  void _applyCategoryFilter(String categoryId) {
    setState(() {
      _selectedCategory = categoryId;
      _isLoading = true;
    });
    _loadProviders().then((_) {
      setState(() {
        _isLoading = false;
      });
    });
  }

  void _applySortFilter(String sortBy) {
    setState(() {
      _selectedSort = sortBy;
      _isLoading = true;
    });
    _loadProviders().then((_) {
      setState(() {
        _isLoading = false;
      });
    });
  }

  void _applyPriceRangeFilter(String priceRange) {
    setState(() {
      _selectedPriceRange = priceRange;
      _isLoading = true;
    });
    _loadProviders().then((_) {
      setState(() {
        _isLoading = false;
      });
    });
  }

  Future<void> _refreshData() async {
    setState(() {
      _isLoading = true;
    });
    await _loadProviders();
    setState(() {
      _isLoading = false;
    });
  }

  void _navigateToBookingFlow(String providerId, String categoryId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BookingFlowScreen(
          providerId: providerId,
          categoryId: categoryId,
          initialCategoryName: widget.initialCategoryName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: widget.initialCategoryName != null
            ? Text(widget.initialCategoryName!)
            : const Text('Find Providers'),
        centerTitle: true,
      ),
      body: _isLoading
          ? _buildLoadingScreen()
          : _hasError
          ? _buildErrorScreen()
          : _buildSearchScreen(),
    );
  }

  Widget _buildLoadingScreen() {
    return const Center(
      child: CircularProgressIndicator(
        color: Color(0xFF0A5C36),
      ),
    );
  }

  Widget _buildErrorScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 64,
              color: Colors.red,
            ),
            const SizedBox(height: 16),
            const Text(
              'Error Loading Providers',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D3748),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: const Color(0xFF718096).withOpacity(0.8),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadData,
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchScreen() {
    return Column(
      children: [
        // Search Bar
        Padding(
          padding: const EdgeInsets.all(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  color: Color(0xFFA0AEC0),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Search providers by name, skills...',
                      hintStyle: TextStyle(color: Color(0xFFA0AEC0)),
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear_rounded, size: 20),
                    onPressed: () {
                      _searchController.clear();
                    },
                  ),
              ],
            ),
          ),
        ),

        // Filters Row
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              // Category Filter
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCategory,
                    onChanged: (value) {
                      if (value != null) _applyCategoryFilter(value);
                    },
                    items: [
                      const DropdownMenuItem(
                        value: 'all',
                        child: Text('All Categories'),
                      ),
                      ..._categories.map((category) {
                        return DropdownMenuItem(
                          value: category['id'] as String,
                          child: Text(category['name'] as String),
                        );
                      }).toList(),
                    ],
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF2D3748),
                    ),
                    icon: const Icon(Icons.arrow_drop_down_rounded),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),

              // Sort Filter
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedSort,
                    onChanged: (value) {
                      if (value != null) _applySortFilter(value);
                    },
                    items: const [
                      DropdownMenuItem(
                        value: 'rating',
                        child: Text('Top Rated'),
                      ),
                      DropdownMenuItem(
                        value: 'experience',
                        child: Text('Most Experienced'),
                      ),
                      DropdownMenuItem(
                        value: 'jobs',
                        child: Text('Most Jobs'),
                      ),
                      DropdownMenuItem(
                        value: 'price_low',
                        child: Text('Price: Low to High'),
                      ),
                      DropdownMenuItem(
                        value: 'price_high',
                        child: Text('Price: High to Low'),
                      ),
                    ],
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF2D3748),
                    ),
                    icon: const Icon(Icons.sort_rounded),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),

              // Price Range Filter
              DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedPriceRange,
                  onChanged: (value) {
                    if (value != null) _applyPriceRangeFilter(value);
                  },
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text('All Prices'),
                    ),
                    DropdownMenuItem(
                      value: 'low',
                      child: Text('Under N\$300/hr'),
                    ),
                    DropdownMenuItem(
                      value: 'medium',
                      child: Text('N\$300 - N\$600/hr'),
                    ),
                    DropdownMenuItem(
                      value: 'high',
                      child: Text('Over N\$600/hr'),
                    ),
                  ],
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF2D3748),
                  ),
                  icon: const Icon(Icons.attach_money_rounded),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ],
          ),
        ),

        // Results Count
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_filteredProviders.length} Providers Found',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF718096),
                ),
              ),
              if (_selectedCategory != 'all')
                Text(
                  _categories
                      .firstWhere(
                        (cat) => cat['id'] == _selectedCategory,
                    orElse: () => {'name': 'Category'},
                  )['name'] as String,
                  style: TextStyle(
                    fontSize: 14,
                    color: const Color(0xFF718096).withOpacity(0.8),
                  ),
                ),
            ],
          ),
        ),

        // Providers List
        Expanded(
          child: _filteredProviders.isEmpty
              ? _buildEmptyResults()
              : RefreshIndicator(
            onRefresh: _refreshData,
            color: const Color(0xFF0A5C36),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _filteredProviders.length,
              itemBuilder: (context, index) {
                return _buildProviderCard(_filteredProviders[index]);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyResults() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.search_off_rounded,
              size: 64,
              color: Color(0xFFCBD5E0),
            ),
            const SizedBox(height: 16),
            const Text(
              'No Providers Found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4A5568),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                _searchQuery.isNotEmpty
                    ? 'Try adjusting your search or filters to find what you\'re looking for'
                    : 'No ${_selectedCategory != 'all' ? _categories.firstWhere((cat) => cat['id'] == _selectedCategory, orElse: () => {'name': 'service'})['name'] : 'service'} providers available at the moment',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: const Color(0xFF718096).withOpacity(0.8),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_searchQuery.isNotEmpty)
                  ElevatedButton(
                    onPressed: () {
                      _searchController.clear();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A5C36),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Clear Search'),
                  ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _selectedCategory = 'all';
                      _selectedPriceRange = 'all';
                      _selectedSort = 'rating';
                      _searchController.clear();
                    });
                    _loadProviders();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0A5C36),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: Color(0xFF0A5C36)),
                    ),
                  ),
                  child: const Text('Clear Filters'),
                ),
              ],
            ),
          ],
        ),
      ),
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
    final reviewsCount = provider['reviews_count'] as int? ?? 0;
    final bio = provider['bio'] as String? ?? '';
    final isVerified = provider['verification_status'] == 'verified';
    final serviceRadius = provider['service_radius'] as int? ?? 10;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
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
            // Header with avatar and basic info
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: const Color(0xFFF7FAFC),
                  backgroundImage: userData?['avatar_url'] != null
                      ? NetworkImage(userData!['avatar_url'] as String)
                      : null,
                  child: userData?['avatar_url'] == null
                      ? const Icon(Icons.person, color: Color(0xFFCBD5E0))
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              userData?['full_name'] as String? ?? 'Provider',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2D3748),
                              ),
                            ),
                          ),
                          if (isVerified)
                            Container(
                              margin: const EdgeInsets.only(left: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F9F4),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: const Color(0xFF0A5C36),
                                  width: 1,
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified_rounded,
                                    size: 12,
                                    color: Color(0xFF0A5C36),
                                  ),
                                  SizedBox(width: 2),
                                  Text(
                                    'Verified',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF0A5C36),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (provider['business_name'] != null)
                        Text(
                          provider['business_name'] as String,
                          style: TextStyle(
                            fontSize: 14,
                            color: const Color(0xFF718096).withOpacity(0.8),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildInfoBadge(
                            Icons.star_rate_rounded,
                            rating > 0 ? rating.toStringAsFixed(1) : 'No rating',
                            rating > 0 ? const Color(0xFFFFB74D) : const Color(0xFFCBD5E0),
                          ),
                          const SizedBox(width: 12),
                          _buildInfoBadge(
                            Icons.reviews_rounded,
                            '$reviewsCount reviews',
                            const Color(0xFF718096),
                          ),
                          const SizedBox(width: 12),
                          _buildInfoBadge(
                            Icons.work_history_rounded,
                            '$completedJobs jobs',
                            const Color(0xFF718096),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Bio
            if (bio.isNotEmpty) ...[
              Text(
                bio,
                style: TextStyle(
                  fontSize: 14,
                  color: const Color(0xFF718096).withOpacity(0.8),
                  height: 1.4,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
            ],

            // Services
            if (services.isNotEmpty) ...[
              const Text(
                'Services Offered:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D3748),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: services.map((service) {
                  final category = service['service_categories'] as Map<String, dynamic>?;
                  final serviceName = category?['name'] as String? ?? 'Service';
                  final price = service['price'] as num? ?? category?['base_price'] as num? ?? 0;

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
                      '$serviceName - N\$$price',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0A5C36),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],

            // Skills
            if (skills.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: skills.map((skill) {
                  final skillName = skill['skill_name'] as String? ?? '';
                  final experience = skill['experience_years'] as int? ?? 1;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F9FA),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color(0xFFE2E8F0),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      '$skillName ($experience yrs)',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF4A5568),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],

            // Footer with pricing and action button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hourly Rate',
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF718096).withOpacity(0.8),
                      ),
                    ),
                    Text(
                      'N\$$hourlyRate/hr',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A5C36),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 12,
                          color: Color(0xFF718096),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Within ${serviceRadius}km',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF718096),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.access_time_outlined,
                          size: 12,
                          color: Color(0xFF718096),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$experienceYears+ years exp',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF718096),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                ElevatedButton(
                  onPressed: () {
                    // For now, navigate to booking flow with the first service category
                    String? firstCategory;
                    if (services.isNotEmpty) {
                      final firstService = services.first;
                      final categoryData = firstService['service_categories'] as Map<String, dynamic>?;
                      if (categoryData != null && categoryData['id'] != null) {
                        firstCategory = categoryData['id'] as String;
                      }
                    }

                    if (firstCategory == null) {
                      firstCategory = widget.initialCategoryId;
                    }

                    if (firstCategory != null) {
                      _navigateToBookingFlow(
                        provider['id'] as String,
                        firstCategory,
                      );
                    } else {
                      // Show error or pick category first
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please select a service category first'),
                          backgroundColor: Color(0xFF0A5C36),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A5C36),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                  child: const Text('Book Now'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoBadge(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: color,
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}