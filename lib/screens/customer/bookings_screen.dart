import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _filteredBookings = [];
  String _selectedFilter = 'all'; // all, upcoming, completed, cancelled
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        setState(() {
          _hasError = true;
          _errorMessage = 'User not logged in';
          _isLoading = false;
        });
        return;
      }

      // FIXED: Load bookings with proper joins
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
          .order('scheduled_time', ascending: false)
          .limit(50); // Limit to prevent too much data

      setState(() {
        _bookings = response;
        _filteredBookings = response;
        _isLoading = false;
        _hasError = false;
      });
    } catch (error) {
      print('Error loading bookings: $error');
      setState(() {
        _hasError = true;
        _errorMessage = 'Failed to load bookings. Please try again.';
        _isLoading = false;
      });
    }
  }

  void _applyFilter(String filter) {
    setState(() {
      _selectedFilter = filter;

      if (filter == 'all') {
        _filteredBookings = _bookings;
      } else if (filter == 'upcoming') {
        _filteredBookings = _bookings.where((booking) {
          final status = booking['status'] as String? ?? '';
          return ['pending', 'accepted', 'enroute', 'arrived', 'in_progress'].contains(status);
        }).toList();
      } else if (filter == 'completed') {
        _filteredBookings = _bookings.where((booking) {
          final status = booking['status'] as String? ?? '';
          return status == 'completed';
        }).toList();
      } else if (filter == 'cancelled') {
        _filteredBookings = _bookings.where((booking) {
          final status = booking['status'] as String? ?? '';
          return status == 'cancelled' || status == 'rejected';
        }).toList();
      }
    });
  }

  Future<void> _refreshBookings() async {
    setState(() {
      _isLoading = true;
    });
    await _loadBookings();
  }

  void _showBookingDetails(Map<String, dynamic> booking) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _buildBookingDetailsSheet(booking),
    );
  }

  Future<void> _cancelBooking(Map<String, dynamic> booking) async {
    final bookingId = booking['id'] as String?;
    if (bookingId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Booking'),
        content: const Text('Are you sure you want to cancel this booking? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _supabase
          .from('bookings')
          .update({
        'status': 'cancelled',
        'cancelled_at': DateTime.now().toUtc().toIso8601String(),
        'cancellation_reason': 'Cancelled by customer',
      })
          .eq('id', bookingId);

      // Refresh the list
      await _refreshBookings();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Booking cancelled successfully'),
            backgroundColor: Color(0xFF0A5C36),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to cancel booking: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Bookings'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refreshBookings,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? _buildLoadingScreen()
          : _hasError
          ? _buildErrorScreen()
          : _bookings.isEmpty
          ? _buildEmptyScreen()
          : _buildBookingsList(),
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
            Text(
              'Error Loading Bookings',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: const Color(0xFF2D3748),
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
              onPressed: _refreshBookings,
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
              Icons.calendar_today_outlined,
              size: 64,
              color: Color(0xFFCBD5E0),
            ),
            const SizedBox(height: 16),
            const Text(
              'No Bookings Yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4A5568),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Book a service to see your appointments here',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF718096),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                // FIXED: Navigate to CategoriesScreen instead of popping
                Navigator.pushNamed(context, '/categories'); // Or use MaterialPageRoute
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A5C36),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
              ),
              child: const Text('Browse Services'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingsList() {
    return Column(
      children: [
        // Filter chips
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('All', 'all'),
                const SizedBox(width: 8),
                _buildFilterChip('Upcoming', 'upcoming'),
                const SizedBox(width: 8),
                _buildFilterChip('Completed', 'completed'),
                const SizedBox(width: 8),
                _buildFilterChip('Cancelled', 'cancelled'),
              ],
            ),
          ),
        ),

        // Results count
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_filteredBookings.length} Bookings',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF718096),
                ),
              ),
              Text(
                _getFilterDescription(),
                style: TextStyle(
                  fontSize: 14,
                  color: const Color(0xFF718096).withOpacity(0.8),
                ),
              ),
            ],
          ),
        ),

        // Bookings list
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refreshBookings,
            color: const Color(0xFF0A5C36),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _filteredBookings.length,
              itemBuilder: (context, index) {
                return _buildBookingCard(_filteredBookings[index]);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _selectedFilter == value;

    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) => _applyFilter(value),
      selectedColor: const Color(0xFF0A5C36),
      backgroundColor: Colors.white,
      side: BorderSide(
        color: isSelected
            ? const Color(0xFF0A5C36)
            : const Color(0xFFE2E8F0),
      ),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : const Color(0xFF4A5568),
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> booking) {
    final serviceCategory = booking['service_categories'] as Map<String, dynamic>?;
    final serviceProvider = booking['service_providers'] as Map<String, dynamic>?;
    final providerUser = serviceProvider?['users'] as Map<String, dynamic>?;
    final status = booking['status'] as String? ?? 'pending';
    final isCancelled = status == 'cancelled' || status == 'rejected';
    final isCompleted = status == 'completed';
    final isUpcoming = !isCancelled && !isCompleted;

    Color statusColor;
    String statusText;
    IconData statusIcon;

    switch (status) {
      case 'accepted':
        statusColor = const Color(0xFF0A5C36);
        statusText = 'Confirmed';
        statusIcon = Icons.check_circle_outline_rounded;
        break;
      case 'in_progress':
        statusColor = const Color(0xFF1E88E5);
        statusText = 'In Progress';
        statusIcon = Icons.play_circle_outline_rounded;
        break;
      case 'enroute':
        statusColor = const Color(0xFFFF9800);
        statusText = 'On The Way';
        statusIcon = Icons.directions_walk_rounded;
        break;
      case 'arrived':
        statusColor = const Color(0xFF20C997);
        statusText = 'Arrived';
        statusIcon = Icons.location_on_outlined;
        break;
      case 'completed':
        statusColor = const Color(0xFF6F42C1);
        statusText = 'Completed';
        statusIcon = Icons.verified_rounded;
        break;
      case 'cancelled':
      case 'rejected':
        statusColor = Colors.red;
        statusText = status == 'cancelled' ? 'Cancelled' : 'Rejected';
        statusIcon = Icons.cancel_outlined;
        break;
      default: // pending
        statusColor = const Color(0xFF718096);
        statusText = 'Pending';
        statusIcon = Icons.schedule_rounded;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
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
            // Header with status and price
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        statusIcon,
                        size: 14,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'N\$${booking['total_price']}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0A5C36),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Service and provider info
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _getColorFromHex(serviceCategory?['color'] ?? '#0A5C36').withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getIconForCategory(serviceCategory?['icon_name'] as String?),
                    color: _getColorFromHex(serviceCategory?['color'] ?? '#0A5C36'),
                    size: 24,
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
                      Row(
                        children: [
                          const Icon(
                            Icons.person_outline_rounded,
                            size: 14,
                            color: Color(0xFF718096),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            providerUser?['full_name'] as String? ?? 'Provider TBA',
                            style: TextStyle(
                              fontSize: 14,
                              color: const Color(0xFF718096).withOpacity(0.8),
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

            // Booking details
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Date & Time',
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
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Service',
                        style: TextStyle(
                          fontSize: 12,
                          color: const Color(0xFF718096).withOpacity(0.8),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        booking['subcategory'] as String? ?? 'General',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (booking['description'] != null) ...[
              const SizedBox(height: 12),
              Text(
                'Description:',
                style: TextStyle(
                  fontSize: 12,
                  color: const Color(0xFF718096).withOpacity(0.8),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                booking['description'] as String,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF2D3748),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],

            const SizedBox(height: 16),

            // Action buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _showBookingDetails(booking),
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
                const SizedBox(width: 8),
                if (isUpcoming && status != 'in_progress')
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _cancelBooking(booking),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                        foregroundColor: Colors.red,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                if (isCompleted)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        // TODO: Add review
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0A5C36),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('Review'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingDetailsSheet(Map<String, dynamic> booking) {
    final serviceCategory = booking['service_categories'] as Map<String, dynamic>?;
    final serviceProvider = booking['service_providers'] as Map<String, dynamic>?;
    final providerUser = serviceProvider?['users'] as Map<String, dynamic>?;
    final status = booking['status'] as String? ?? 'pending';
    final scheduledTime = booking['scheduled_time'] as String?;
    final address = booking['location_address'] as String?;
    final description = booking['description'] as String?;
    final customerNotes = booking['customer_notes'] as String?;
    final providerNotes = booking['provider_notes'] as String?;
    final cancelledAt = booking['cancelled_at'] as String?;
    final completedAt = booking['completed_at'] as String?;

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
      case 'completed':
        statusColor = const Color(0xFF6F42C1);
        statusText = 'Completed';
        break;
      case 'cancelled':
      case 'rejected':
        statusColor = Colors.red;
        statusText = status == 'cancelled' ? 'Cancelled' : 'Rejected';
        break;
      default:
        statusColor = const Color(0xFF718096);
        statusText = 'Pending';
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Booking Details',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: const Color(0xFF2D3748),
                  ),
                ),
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

            const SizedBox(height: 20),

            // Service Info
            _buildDetailRow(
              'Service',
              serviceCategory?['name'] as String? ?? 'Service',
            ),
            _buildDetailRow(
              'Subcategory',
              booking['subcategory'] as String? ?? 'General',
            ),
            _buildDetailRow(
              'Provider',
              providerUser?['full_name'] as String? ?? 'Provider TBA',
            ),

            const SizedBox(height: 16),

            // Timing
            _buildDetailRow(
              'Scheduled Time',
              scheduledTime != null
                  ? DateFormat('MMM dd, yyyy • h:mm a').format(
                DateTime.parse(scheduledTime).toLocal(),
              )
                  : 'Not scheduled',
            ),
            if (completedAt != null)
              _buildDetailRow(
                'Completed At',
                DateFormat('MMM dd, yyyy • h:mm a').format(
                  DateTime.parse(completedAt).toLocal(),
                ),
              ),
            if (cancelledAt != null)
              _buildDetailRow(
                'Cancelled At',
                DateFormat('MMM dd, yyyy • h:mm a').format(
                  DateTime.parse(cancelledAt).toLocal(),
                ),
              ),

            const SizedBox(height: 16),

            // Location
            if (address != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Location',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF718096).withOpacity(0.8),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    address,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),

            // Description
            if (description != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Description',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF718096).withOpacity(0.8),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),

            // Notes
            if (customerNotes != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your Notes',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF718096).withOpacity(0.8),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    customerNotes,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),

            if (providerNotes != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Provider Notes',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF718096).withOpacity(0.8),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    providerNotes,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),

            const Divider(height: 32),

            // Price breakdown
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Price',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3748),
                  ),
                ),
                Text(
                  'N\$${booking['total_price']}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0A5C36),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            if (booking['platform_fee'] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Platform Fee (${booking['commission_percentage']}%)',
                      style: TextStyle(
                        fontSize: 14,
                        color: const Color(0xFF718096).withOpacity(0.8),
                      ),
                    ),
                    Text(
                      'N\$${booking['platform_fee']}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                  ],
                ),
              ),

            if (booking['provider_earnings'] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Provider Earnings',
                      style: TextStyle(
                        fontSize: 14,
                        color: const Color(0xFF718096).withOpacity(0.8),
                      ),
                    ),
                    Text(
                      'N\$${booking['provider_earnings']}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF2D3748),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 24),

            // Action buttons
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                child: const Text('Close'),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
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

  // Helper Methods
  String _getFilterDescription() {
    switch (_selectedFilter) {
      case 'upcoming':
        return 'Upcoming bookings';
      case 'completed':
        return 'Completed bookings';
      case 'cancelled':
        return 'Cancelled bookings';
      default:
        return 'All bookings';
    }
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