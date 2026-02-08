import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:handl_2/screens/auth/welcome_screen.dart';
import 'package:handl_2/screens/customer/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    // ⚠️ REPLACE THESE WITH YOUR ACTUAL SUPABASE CREDENTIALS
    url: 'https://ruezlcsxafttwnnbqdnd.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJ1ZXpsY3N4YWZ0dHdubmJxZG5kIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Njg0MTA3MTAsImV4cCI6MjA4Mzk4NjcxMH0.VfNWs0t4LtOmkb8KCSVOFfJX9eggOQsUCX5xkkaPAhk',
    // authCallbackUrlHostname: 'login-callback', // For deep linking (optional)
  );

  runApp(const HandlApp());
}

class HandlApp extends StatefulWidget {
  const HandlApp({super.key});

  @override
  State<HandlApp> createState() => _HandlAppState();
}

class _HandlAppState extends State<HandlApp> {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Handl Customer',
      debugShowCheckedModeBanner: false,
      theme: _buildCustomerTheme(),
      home: const AuthWrapper(),
    );
  }

  ThemeData _buildCustomerTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF0A5C36),
        brightness: Brightness.light,
        primary: const Color(0xFF0A5C36),
        secondary: const Color(0xFF1E88E5),
        tertiary: const Color(0xFF20C997),
        background: const Color(0xFFF9F9F9),
        surface: Colors.white,
        onPrimary: Colors.white,
        onBackground: const Color(0xFF2D3748),
      ),
      fontFamily: 'Inter',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: Color(0xFF2D3748),
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: Color(0xFF2D3748)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0A5C36),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xFF0A5C36),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF0A5C36), width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF0A5C36),
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}

// Auth wrapper to handle authentication state
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final _supabase = Supabase.instance.client;
  User? _user;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _getInitialUser();
    // Listen to auth state changes
    _supabase.auth.onAuthStateChange.listen((AuthState data) {
      print('Auth state changed: ${data.event}');
      _handleAuthChange(data);
    });
  }

  Future<void> _getInitialUser() async {
    print('Getting initial user...');
    final user = _supabase.auth.currentUser;
    print('Current user: ${user?.id}');
    setState(() {
      _user = user;
      _isLoading = false;
    });
  }

  void _handleAuthChange(AuthState data) {
    print('Auth change detected - Event: ${data.event}');

    if (data.event == AuthChangeEvent.signedIn) {
      print('User signed in: ${data.session?.user?.id}');
      setState(() {
        _user = data.session!.user;
      });
    } else if (data.event == AuthChangeEvent.signedOut) {
      print('User signed out');
      setState(() {
        _user = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    print('Building AuthWrapper, user: ${_user?.id}, loading: $_isLoading');

    if (_isLoading) {
      return _buildLoadingScreen();
    }

    if (_user == null) {
      print('No user, showing WelcomeScreen');
      return const WelcomeScreen();
    }

    // User is logged in, verify they're a customer
    return FutureBuilder(
      future: _getUserProfile(),
      builder: (context, snapshot) {
        print('FutureBuilder state: ${snapshot.connectionState}');

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingScreen();
        }

        if (snapshot.hasError) {
          print('Error fetching profile: ${snapshot.error}');
          return _buildErrorScreen(snapshot.error.toString());
        }

        final userProfile = snapshot.data;
        print('User profile: $userProfile');

        if (userProfile == null) {
          // User exists in auth but not in our users table
          return _buildProfileSetupScreen();
        }

        final userType = userProfile['user_type'] as String;
        print('User type: $userType');

        // Verify user is a customer
        if (userType == 'provider') {
          print('Provider detected, denying access');
          return _buildWrongRoleScreen();
        }

        print('Navigating to CustomerHomeScreen');
        return const CustomerHomeScreen();
      },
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
              'Loading Handl...',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: const Color(0xFF4A5568),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorScreen(String error) {
    return Scaffold(
      body: Center(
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
              const SizedBox(height: 20),
              Text(
                'Something went wrong',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: const Color(0xFF2D3748),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                error.length > 100 ? '${error.substring(0, 100)}...' : error,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF718096),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  _supabase.auth.signOut();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A5C36),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWrongRoleScreen() {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.person_off_rounded,
                size: 64,
                color: Color(0xFF0A5C36),
              ),
              const SizedBox(height: 20),
              Text(
                'This app is for Customers',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: const Color(0xFF2D3748),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'You are logged in as a service provider. '
                    'Please use the Handl Provider app to manage your services.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF718096),
                ),
              ),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: () {
                  _supabase.auth.signOut();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A5C36),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileSetupScreen() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Profile'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.person_add_alt_1_rounded,
                size: 64,
                color: Color(0xFF0A5C36),
              ),
              const SizedBox(height: 20),
              Text(
                'Complete your profile',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: const Color(0xFF2D3748),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Your account was created, but we need to set up your profile',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF718096),
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    _supabase.auth.signOut();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A5C36),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Sign Out and Try Again'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<Map<String, dynamic>?> _getUserProfile() async {
    try {
      if (_user == null) return null;

      print('Fetching user profile for ID: ${_user!.id}');
      final response = await _supabase
          .from('users')
          .select()
          .eq('id', _user!.id)
          .maybeSingle();

      print('Profile response: $response');
      return response as Map<String, dynamic>?;
    } catch (e) {
      print('Error fetching user profile: $e');
      return null;
    }
  }
}