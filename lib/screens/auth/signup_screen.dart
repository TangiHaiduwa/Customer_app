// lib/screens/signup_screen.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'login_screen.dart';
import 'welcome_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Add DOB controller
  final _dobController = TextEditingController();
  DateTime? _selectedDate;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  // Terms acceptance checkboxes
  bool _agreeToTerms = false;
  bool _agreeToPrivacy = false;

  // Add age verification
  bool _isOver18 = false;

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      helpText: 'SELECT YOUR DATE OF BIRTH',
      cancelText: 'CANCEL',
      confirmText: 'CONFIRM',
      fieldLabelText: 'Date of Birth',
      fieldHintText: 'MM/DD/YYYY',
      errorFormatText: 'Enter valid date',
      errorInvalidText: 'Enter date in valid range',
    );

    if (picked != null) {
      final age = _calculateAge(picked);
      final isAdult = age >= 18;

      setState(() {
        _selectedDate = picked;
        _dobController.text = DateFormat('yyyy-MM-dd').format(picked);
        _isOver18 = isAdult;
      });

      if (!isAdult) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('You must be at least 18 years old to register. Your age: $age years'),
            backgroundColor: Colors.red.shade400,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  int _calculateAge(DateTime birthDate) {
    final currentDate = DateTime.now();
    int age = currentDate.year - birthDate.year;
    final monthDifference = currentDate.month - birthDate.month;

    if (monthDifference < 0 || (monthDifference == 0 && currentDate.day < birthDate.day)) {
      age--;
    }

    return age;
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;

    // Validate age
    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select your date of birth'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_isOver18) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must be at least 18 years old to register'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Check terms acceptance before proceeding
    if (!_agreeToTerms || !_agreeToPrivacy) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please agree to the Terms of Service and Privacy Policy'),
          backgroundColor: Color(0xFF0A5C36),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      print('Starting customer signup process...');

      // 1. Sign up with Supabase Auth
      final authResponse = await Supabase.instance.client.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        data: {
          'full_name': _nameController.text.trim(),
          'user_type': 'customer', // CHANGED: Now 'customer' instead of 'provider'
        },
      );

      print('Auth response received: ${authResponse.user?.id}');

      if (authResponse.user != null) {
        print('User created in auth, ID: ${authResponse.user!.id}');

        // Create customer profile
        await _createCustomerProfile(authResponse.user!.id);

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account created successfully! You can now sign in.'),
            backgroundColor: Color(0xFF0A5C36),
            duration: Duration(seconds: 3),
          ),
        );

        // Navigate to login screen
        Future.delayed(const Duration(milliseconds: 500), () {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const LoginScreen()),
          );
        });
      } else if (authResponse.user == null && authResponse.session == null) {
        // Email confirmation required (Supabase auto-sends email)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please check your email to confirm your account'),
            backgroundColor: Color(0xFF0A5C36),
          ),
        );

        // Navigate to login
        Future.delayed(const Duration(milliseconds: 500), () {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const LoginScreen()),
          );
        });
      }
    } on AuthException catch (error) {
      print('Auth error: ${error.message}');
      String errorMessage = error.message;

      // More user-friendly error messages
      if (error.message.contains('already registered')) {
        errorMessage = 'This email is already registered. Please sign in instead.';
      } else if (error.message.contains('weak password')) {
        errorMessage = 'Password is too weak. Please use a stronger password.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red.shade400,
        ),
      );
    } catch (error, stackTrace) {
      print('General error: $error');
      print('Stack trace: $stackTrace');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Registration failed. Please try again.'),
          backgroundColor: Colors.red.shade400,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _createCustomerProfile(String userId) async {
    try {
      print('Creating customer profile for ID: $userId');

      // Prepare customer data
      final userData = {
        'id': userId,
        'email': _emailController.text.trim(),
        'full_name': _nameController.text.trim(),
        'user_type': 'customer', // CHANGED: Customer account
        'date_of_birth': _dobController.text,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        // Store acceptance timestamps
        'agreed_to_terms_at': DateTime.now().toUtc().toIso8601String(),
        'agreed_to_privacy_at': DateTime.now().toUtc().toIso8601String(),
      };

      // Add phone if provided
      if (_phoneController.text.isNotEmpty) {
        userData['phone'] = _phoneController.text.trim();
      }

      print('Customer data: $userData');

      // Create customer in users table
      final userResponse = await Supabase.instance.client
          .from('users')
          .insert(userData);

      print('Customer profile created in users table: $userResponse');

    } catch (error, stackTrace) {
      print('Error creating customer profile: $error');
      print('Stack trace: $stackTrace');

      // Try to delete the auth user if profile creation fails
      try {
        print('Attempting to delete auth user due to profile creation failure...');
        await Supabase.instance.client.auth.admin.deleteUser(userId);
        print('Auth user deleted');
      } catch (deleteError) {
        print('Failed to delete auth user: $deleteError');
      }

      rethrow;
    }
  }

  // Function to show Terms & Conditions in a popup
  Future<void> _showTermsPopup(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Terms & Conditions',
          style: TextStyle(
            color: Color(0xFF0A5C36),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'VectorKite Terms & Conditions',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 16),

              const Text(
                '1. Introduction',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'VectorKite ("the Platform") is a digital marketplace operated by Starkite Technologies, registered in the Republic of Namibia. VectorKite connects users with independent service providers such as handymen, plumbers, cleaners, and other professionals. By using the Platform, you agree to these Terms.',
              ),

              const SizedBox(height: 16),
              const Text(
                '2. Platform Nature',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'VectorKite does not provide services directly. All service providers are independent contractors. Starkite Technologies is not an employer, agent, or partner of service providers.',
              ),

              const SizedBox(height: 16),
              const Text(
                '3. Eligibility',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'You must:\n• Be 18 years or older\n• Provide accurate information\n• Use the Platform lawfully',
              ),

              const SizedBox(height: 16),
              const Text(
                '4. Bookings & Payments',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '• Prices are shown before booking confirmation\n• Payments may be processed via third-party providers\n• VectorKite may charge a platform service fee or commission',
              ),

              const SizedBox(height: 16),
              const Text(
                '5. Cancellations & Refunds',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '• Cancellation rules may vary per service\n• Refunds are subject to provider and platform policies',
              ),

              const SizedBox(height: 16),
              const Text(
                '6. Ratings & Reviews',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Users may submit honest feedback. Fake, abusive, or misleading content may be removed.',
              ),

              const SizedBox(height: 16),
              const Text(
                '7. Liability Disclaimer',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'To the fullest extent permitted by Namibian law:\n• Starkite Technologies and VectorKite are not liable for service quality, damages, injuries, or losses\n• Services are used at the user\'s own risk',
              ),

              const SizedBox(height: 16),
              const Text(
                '8. Disputes',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Disputes should be resolved between the user and service provider. VectorKite may assist but is not obligated to mediate.',
              ),

              const SizedBox(height: 16),
              const Text(
                '9. Intellectual Property',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'All platform content belongs to Starkite Technologies.',
              ),

              const SizedBox(height: 16),
              const Text(
                '10. Termination',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'We may suspend or terminate accounts for violations.',
              ),

              const SizedBox(height: 16),
              const Text(
                '11. Governing Law',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Governed by the laws of the Republic of Namibia, including the Electronic Transactions Act, 2019.',
              ),

              const SizedBox(height: 16),
              const Text(
                '12. Contact',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Email: alexshapwa@gmail.com\nStarkite Technologies\nNamibia',
              ),
            ],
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

  // Function to show Privacy Policy in a popup
  Future<void> _showPrivacyPopup(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Privacy Policy',
          style: TextStyle(
            color: Color(0xFF0A5C36),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'VectorKite Privacy Policy',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 16),

              const Text(
                '1. Data Controller',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Starkite Technologies operates VectorKite and controls user data.',
              ),

              const SizedBox(height: 16),
              const Text(
                '2. Data We Collect',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '• Name\n• Phone number\n• Email\n• Location data\n• Booking history\n• Ratings & reviews\n• Payment data (handled by third parties)',
              ),

              const SizedBox(height: 16),
              const Text(
                '3. Use of Data',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '• Account management\n• Service matching\n• Payments & bookings\n• Security & fraud prevention\n• Customer support',
              ),

              const SizedBox(height: 16),
              const Text(
                '4. Data Sharing',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'We share data only with:\n• Service providers (booking-related info only)\n• Payment processors\n• Authorities if legally required\n\nWe do not sell data.',
              ),

              const SizedBox(height: 16),
              const Text(
                '5. Data Security',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Reasonable technical and organizational safeguards are used.',
              ),

              const SizedBox(height: 16),
              const Text(
                '6. User Rights',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Users may:\n• Access data\n• Request correction or deletion\n• Withdraw consent',
              ),

              const SizedBox(height: 16),
              const Text(
                '7. Location Services',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Used only to match nearby providers. Users can disable location permissions.',
              ),

              const SizedBox(height: 16),
              const Text(
                '8. Children',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Not intended for users under 18.',
              ),

              const SizedBox(height: 16),
              const Text(
                '9. Updates',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Policy updates will be posted on the platform.',
              ),

              const SizedBox(height: 16),
              const Text(
                '10. Contact',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Email: alexshapwa@gmail.com\nStarkite Technologies\nNamibia',
              ),
            ],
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
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const WelcomeScreen()),
          ),
        ),
        title: const Text('Create Customer Account'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    'Create your customer account',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: const Color(0xFF2D3748),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Join our community to find trusted service professionals',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: const Color(0xFF718096),
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Role indicator (Updated for customer)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A5C36).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF0A5C36).withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.person_rounded,
                          color: const Color(0xFF0A5C36),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Customer Account',
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  color: const Color(0xFF0A5C36),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'You must be 18+ years old to create an account',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFF4A5568),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Name field
                  Text(
                    'Full Name',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: const Color(0xFF4A5568),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      hintText: 'John Smith',
                      prefixIcon: const Icon(Icons.person_rounded),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your name';
                      }
                      if (value.trim().split(' ').length < 2) {
                        return 'Please enter your full name';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  // Date of Birth field
                  Text(
                    'Date of Birth',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: const Color(0xFF4A5568),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _dobController,
                    readOnly: true,
                    decoration: InputDecoration(
                      hintText: 'Select your date of birth',
                      prefixIcon: const Icon(Icons.calendar_today_rounded),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.calendar_month_rounded),
                        onPressed: () => _selectDate(context),
                      ),
                    ),
                    onTap: () => _selectDate(context),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please select your date of birth';
                      }
                      return null;
                    },
                  ),
                  if (_selectedDate != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          Icon(
                            _isOver18 ? Icons.check_circle : Icons.error,
                            color: _isOver18 ? Colors.green : Colors.red,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isOver18
                                ? 'You are ${_calculateAge(_selectedDate!)} years old'
                                : 'You must be 18+ years old to register',
                            style: TextStyle(
                              color: _isOver18 ? Colors.green : Colors.red,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 24),

                  // Email field
                  Text(
                    'Email',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: const Color(0xFF4A5568),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      hintText: 'you@example.com',
                      prefixIcon: const Icon(Icons.email_rounded),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your email';
                      }
                      if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
                        return 'Please enter a valid email';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  // Phone field (optional)
                  Text(
                    'Phone Number (Optional)',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: const Color(0xFF4A5568),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: '+264 81 123 4567',
                      prefixIcon: const Icon(Icons.phone_rounded),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Password field
                  Text(
                    'Password',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: const Color(0xFF4A5568),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      hintText: 'Create a strong password (min. 8 characters)',
                      prefixIcon: const Icon(Icons.lock_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                        ),
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a password';
                      }
                      if (value.length < 8) {
                        return 'Password must be at least 8 characters';
                      }
                      // Password strength check
                      if (!RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).+$').hasMatch(value)) {
                        return 'Password should include uppercase, lowercase and numbers';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  // Confirm password field
                  Text(
                    'Confirm Password',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: const Color(0xFF4A5568),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                      hintText: 'Confirm your password',
                      prefixIcon: const Icon(Icons.lock_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                        ),
                        onPressed: () {
                          setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                        },
                      ),
                    ),
                    validator: (value) {
                      if (value != _passwordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 32),

                  // Terms and Privacy acceptance
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F9FA),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Required Agreements',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Terms of Service checkbox with View button
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              value: _agreeToTerms,
                              onChanged: (bool? value) {
                                setState(() {
                                  _agreeToTerms = value ?? false;
                                });
                              },
                              activeColor: const Color(0xFF0A5C36),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'Terms of Service',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF0A5C36),
                                        ),
                                      ),
                                      const Spacer(),
                                      TextButton(
                                        onPressed: () {
                                          _showTermsPopup(context);
                                        },
                                        child: const Text(
                                          'View Terms',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF0A5C36),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'I agree to the Terms of Service governing my use of VectorKite',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _agreeToTerms ? const Color(0xFF4A5568) : const Color(0xFF718096),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // Privacy Policy checkbox with View button
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              value: _agreeToPrivacy,
                              onChanged: (bool? value) {
                                setState(() {
                                  _agreeToPrivacy = value ?? false;
                                });
                              },
                              activeColor: const Color(0xFF0A5C36),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'Privacy Policy',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF0A5C36),
                                        ),
                                      ),
                                      const Spacer(),
                                      TextButton(
                                        onPressed: () {
                                          _showPrivacyPopup(context);
                                        },
                                        child: const Text(
                                          'View Policy',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF0A5C36),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'I agree to how my personal data is collected and used by VectorKite',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _agreeToPrivacy ? const Color(0xFF4A5568) : const Color(0xFF718096),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 8),
                        const Text(
                          'You must accept both agreements to proceed',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF718096),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Continue button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _signUp,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0A5C36),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                          : const Text(
                        'Create Account',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Sign in link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Already have an account? ',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF718096),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(builder: (context) => const LoginScreen()),
                          );
                        },
                        child: const Text('Sign In'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _dobController.dispose();
    super.dispose();
  }
}