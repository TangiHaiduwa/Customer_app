import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:handl_2/screens/customer/create_booking_screen.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _popularCategories = [];
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      // Load all active categories
      final categoriesResponse = await _supabase
          .from('service_categories')
          .select()
          .eq('is_active', true)
          .order('name');

      final categoriesList = (categoriesResponse as List).cast<Map<String, dynamic>>();

      // Load provider counts for each category
      final futures = categoriesList.map((category) async {
        try {
          // Get provider IDs who offer this category from provider_services
          final providersWithCategory = await _supabase
              .from('provider_services')
              .select('provider_id')
              .eq('category_id', category['id'])
              .eq('is_active', true);

          int providersCount = 0;
          double averageRating = 0.0;

          if (providersWithCategory != null && providersWithCategory.isNotEmpty) {
            providersCount = providersWithCategory.length;

            // Get provider IDs
            final List<String> providerIds = (providersWithCategory as List)
                .map((p) => p['provider_id'] as String)
                .toList();

            if (providerIds.isNotEmpty) {
              // Load average rating for the category from service_providers
              final ratingsResponse = await _supabase
                  .from('service_providers')
                  .select('average_rating')
                  .inFilter('id', providerIds);

              final ratings = (ratingsResponse as List)
                  .where((r) => r['average_rating'] != null)
                  .map((r) => (r['average_rating'] as num).toDouble())
                  .toList();

              if (ratings.isNotEmpty) {
                averageRating = ratings.reduce((a, b) => a + b) / ratings.length;
              }
            }
          }

          return {
            ...category,
            'providers_count': providersCount,
            'average_rating': averageRating,
          };
        } catch (error) {
          print('Error loading details for category ${category['id']}: $error');
          return {
            ...category,
            'providers_count': 0,
            'average_rating': 0.0,
          };
        }
      }).toList();

      final categoriesWithDetails = await Future.wait(futures);

      // Sort by provider count to get popular categories
      final sortedCategories = List<Map<String, dynamic>>.from(categoriesWithDetails)
        ..sort((a, b) => (b['providers_count'] as int).compareTo(a['providers_count'] as int));

      setState(() {
        _categories = List<Map<String, dynamic>>.from(categoriesWithDetails);
        _popularCategories = sortedCategories.take(4).toList();
        _isLoading = false;
        _hasError = false;
      });
    } catch (error) {
      print('Error loading categories: $error');
      setState(() {
        _hasError = true;
        _errorMessage = 'Failed to load categories. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshCategories() async {
    setState(() {
      _isLoading = true;
    });
    await _loadCategories();
    setState(() {
      _isLoading = false;
    });
  }

  void _navigateToProviderSearch(String categoryId, String categoryName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const CreateBookingScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Services'),
        centerTitle: true,
      ),
      body: _isLoading
          ? _buildLoadingScreen()
          : _hasError
          ? _buildErrorScreen()
          : _categories.isEmpty
          ? _buildEmptyScreen()
          : _buildCategoriesList(),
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
              'Error Loading Categories',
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
              onPressed: _refreshCategories,
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.category_outlined,
              size: 64,
              color: Color(0xFFCBD5E0),
            ),
            const SizedBox(height: 16),
            const Text(
              'No Services Available',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4A5568),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Check back later for available services',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF718096),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _refreshCategories,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A5C36),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
              ),
              child: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoriesList() {
    return RefreshIndicator(
      onRefresh: _refreshCategories,
      color: const Color(0xFF0A5C36),
      child: CustomScrollView(
        slivers: [
          // Popular Categories Section
          if (_popularCategories.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Popular Services',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Most booked services in your area',
                      style: TextStyle(
                        fontSize: 14,
                        color: const Color(0xFF718096).withOpacity(0.8),
                      ),
                    ),
                    const SizedBox(height: 16),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.85, // FIXED: Changed from 1.2 to 0.85
                      ),
                      itemCount: _popularCategories.length,
                      itemBuilder: (context, index) {
                        final category = _popularCategories[index];
                        return _buildPopularCategoryCard(category);
                      },
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),

          // All Categories Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'All Services',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Browse all available service categories',
                    style: TextStyle(
                      fontSize: 14,
                      color: const Color(0xFF718096).withOpacity(0.8),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),

          // All Categories List
          SliverList(
            delegate: SliverChildBuilderDelegate(
                  (context, index) {
                final category = _categories[index];
                return Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, index == _categories.length - 1 ? 20 : 12),
                  child: _buildCategoryCard(category),
                );
              },
              childCount: _categories.length,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPopularCategoryCard(Map<String, dynamic> category) {
    final providerCount = category['providers_count'] as int? ?? 0;
    final avgRating = category['average_rating'] as double? ?? 0.0;
    final color = _getColorFromHex(category['color'] ?? '#0A5C36');

    return GestureDetector(
      onTap: () => _navigateToProviderSearch(
        category['id'] as String,
        category['name'] as String,
      ),
      child: Container(
        constraints: BoxConstraints(
          minHeight: 160,
        ),
        decoration: BoxDecoration(
          color: color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: color.withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _getIconForCategory(category['icon_name'] as String?),
                      color: color,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    category['name'] as String,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D3748),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.people_outline_rounded,
                        size: 14,
                        color: color,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '$providerCount providers',
                          style: TextStyle(
                            fontSize: 12,
                            color: color,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.star_rate_rounded,
                        size: 14,
                        color: avgRating > 0 ? const Color(0xFFFFB74D) : const Color(0xFFCBD5E0),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          avgRating > 0 ? avgRating.toStringAsFixed(1) : 'No ratings',
                          style: TextStyle(
                            fontSize: 12,
                            color: avgRating > 0 ? const Color(0xFF2D3748) : const Color(0xFFCBD5E0),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'From N\$${category['base_price']}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryCard(Map<String, dynamic> category) {
    final providerCount = category['providers_count'] as int? ?? 0;
    final avgDuration = category['avg_duration_minutes'] as int? ?? 60;
    final color = _getColorFromHex(category['color'] ?? '#0A5C36');

    return GestureDetector(
      onTap: () => _navigateToProviderSearch(
        category['id'] as String,
        category['name'] as String,
      ),
      child: Container(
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
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _getIconForCategory(category['icon_name'] as String?),
                  color: color,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category['name'] as String,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      category['description'] as String? ?? '',
                      style: TextStyle(
                        fontSize: 14,
                        color: const Color(0xFF718096).withOpacity(0.8),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildCategoryDetail(
                          Icons.people_outline_rounded,
                          '$providerCount providers',
                          color,
                        ),
                        const SizedBox(width: 12),
                        _buildCategoryDetail(
                          Icons.access_time_rounded,
                          '$avgDuration mins',
                          color,
                        ),
                        const SizedBox(width: 12),
                        _buildCategoryDetail(
                          Icons.attach_money_rounded,
                          'From N\$${category['base_price']}',
                          color,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFFCBD5E0),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryDetail(IconData icon, String text, Color color) {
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

  // Helper Methods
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
}