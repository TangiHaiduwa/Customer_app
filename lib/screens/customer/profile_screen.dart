import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:handl_2/screens/auth/welcome_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _supabase = Supabase.instance.client;
  Map<String, dynamic>? _userProfile;
  bool _isLoading = true;
  bool _isEditing = false;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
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
          _nameController.text = response['full_name'] ?? '';
          _phoneController.text = response['phone'] ?? '';
          _addressController.text = response['location_address'] ?? '';
          _isLoading = false;
        });
      }
    } catch (error) {
      print('Error loading user profile: $error');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _updateProfile() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final updates = {
          'full_name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'location_address': _addressController.text.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };

        await _supabase
            .from('users')
            .update(updates)
            .eq('id', user.id);

        // Refresh profile
        await _loadUserProfile();

        setState(() {
          _isEditing = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully'),
            backgroundColor: Color(0xFF0A5C36),
          ),
        );
      }
    } catch (error) {
      print('Error updating profile: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update profile: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _signOut() async {
    try {
      await _supabase.auth.signOut();

      // Navigate to welcome screen
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const WelcomeScreen()),
            (route) => false,
      );
    } catch (error) {
      print('Error signing out: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error signing out: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Function to show terms dialog
  Future<void> _showTermsDialog(BuildContext context, String title, String content) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Text(
            content,
            style: const TextStyle(fontSize: 14),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildLoadingScreen();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        centerTitle: true,
        actions: [
          if (!_isEditing)
            IconButton(
              icon: const Icon(Icons.edit_rounded),
              onPressed: () {
                setState(() {
                  _isEditing = true;
                });
              },
            ),
        ],
      ),
      body: _buildProfileScreen(),
    );
  }

  Widget _buildLoadingScreen() {
    return const Center(
      child: CircularProgressIndicator(
        color: Color(0xFF0A5C36),
      ),
    );
  }

  Widget _buildProfileScreen() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Profile Header
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: const Color(0xFF0A5C36),
                    child: Text(
                      _userProfile?['full_name']?.substring(0, 1).toUpperCase() ?? 'C',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_isEditing)
                    Column(
                      children: [
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Full Name',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person_rounded),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone Number',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.phone_rounded),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _addressController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Address',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.location_on_rounded),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  setState(() {
                                    _isEditing = false;
                                    // Reset controllers to original values
                                    _nameController.text = _userProfile?['full_name'] ?? '';
                                    _phoneController.text = _userProfile?['phone'] ?? '';
                                    _addressController.text = _userProfile?['location_address'] ?? '';
                                  });
                                },
                                child: const Text('Cancel'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _updateProfile,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0A5C36),
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Save'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  else
                    Column(
                      children: [
                        Text(
                          _userProfile?['full_name'] ?? 'Customer',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _userProfile?['email'] ?? 'No email',
                          style: TextStyle(
                            fontSize: 16,
                            color: const Color(0xFF718096).withOpacity(0.8),
                          ),
                        ),
                        if (_userProfile?['phone'] != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _userProfile!['phone'] as String,
                            style: TextStyle(
                              fontSize: 16,
                              color: const Color(0xFF718096).withOpacity(0.8),
                            ),
                          ),
                        ],
                        if (_userProfile?['location_address'] != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _userProfile!['location_address'] as String,
                            style: TextStyle(
                              fontSize: 14,
                              color: const Color(0xFF718096).withOpacity(0.8),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Account Info
          const Text(
            'Account Information',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.email_rounded, color: Color(0xFF0A5C36)),
                  title: const Text('Email'),
                  subtitle: Text(_userProfile?['email'] ?? 'No email'),
                ),
                ListTile(
                  leading: const Icon(Icons.person_rounded, color: Color(0xFF0A5C36)),
                  title: const Text('Account Type'),
                  subtitle: Text(
                    (_userProfile?['user_type'] as String? ?? 'customer')
                        .toUpperCase()
                        .replaceAll('_', ' '),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.calendar_today_rounded, color: Color(0xFF0A5C36)),
                  title: const Text('Member Since'),
                  subtitle: Text(
                    _formatDate(_userProfile?['created_at'] as String?),
                  ),
                ),
                // ADDED: Show terms acceptance date if available
                if (_userProfile?['agreed_to_terms_at'] != null)
                  ListTile(
                    leading: const Icon(Icons.gavel_rounded, color: Color(0xFF0A5C36)),
                    title: const Text('Terms Accepted'),
                    subtitle: Text(
                      _formatDate(_userProfile?['agreed_to_terms_at'] as String?),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ADDED: Terms & Conditions Section
          const Text(
            'Legal & Support',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.description_rounded, color: Color(0xFF0A5C36)),
                  title: const Text('Terms of Service'),
                  subtitle: const Text('Read our terms and conditions'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    _showTermsDialog(
                      context,
                      'Terms of Service',
                      'By using VectorKite, you agree to our Terms of Service which include:\n\n'
                          '1. You must be 18+ to use the platform\n'
                          '2. Service providers are independent contractors\n'
                          '3. Platform is not liable for service quality\n'
                          '4. Payments processed via third-party providers\n'
                          '5. Cancellation rules vary per service\n\n'
                          'For complete terms, visit: vector-kite.com/terms',
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_rounded, color: Color(0xFF0A5C36)),
                  title: const Text('Privacy Policy'),
                  subtitle: const Text('How we handle your data'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    _showTermsDialog(
                      context,
                      'Privacy Policy',
                      'We collect and use your data for:\n\n'
                          '• Account management\n'
                          '• Service matching\n'
                          '• Payments & bookings\n'
                          '• Security & fraud prevention\n'
                          '• Customer support\n\n'
                          'We share data only with service providers and payment processors.\n'
                          'We do not sell your data.\n\n'
                          'For complete privacy policy, visit: vector-kite.com/privacy',
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.help_outline_rounded, color: Color(0xFF0A5C36)),
                  title: const Text('Help Center'),
                  subtitle: const Text('Get help and support'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    // TODO: Navigate to help center
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.contact_support_rounded, color: Color(0xFF0A5C36)),
                  title: const Text('Contact Support'),
                  subtitle: const Text('Email: alexshapwa@gmail.com'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    // TODO: Contact support
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Settings
          const Text(
            'Settings',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.notifications_rounded, color: Color(0xFF0A5C36)),
                  title: const Text('Notifications'),
                  trailing: Switch(
                    value: true,
                    onChanged: (value) {
                      // TODO: Update notification settings
                    },
                    activeColor: const Color(0xFF0A5C36),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.language_rounded, color: Color(0xFF0A5C36)),
                  title: const Text('Language'),
                  trailing: const Text('English'),
                  onTap: () {
                    // TODO: Language selection
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Sign Out Button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _signOut,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.red),
                foregroundColor: Colors.red,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.logout_rounded, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Sign Out',
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  String _formatDate(String? isoString) {
    if (isoString == null) return 'Unknown';

    try {
      final dateTime = DateTime.parse(isoString).toLocal();
      return DateFormat('MMM dd, yyyy').format(dateTime);
    } catch (e) {
      return 'Invalid date';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }
}