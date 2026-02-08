import 'package:flutter/material.dart';
import 'dart:math';

import 'login_screen.dart';
import 'signup_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Header with trust badge
                _buildTrustHeader(context),
                const SizedBox(height: 20),
                // Hero section with gradient circle
                _buildHeroIllustration(context),
                const SizedBox(height: 32),
                // App name and tagline
                _buildAppBranding(context),
                const SizedBox(height: 28),
                // Trust statement with modern cards
                _buildTrustStatement(context),
                const SizedBox(height: 32),
                // Action buttons
                _buildActionButtons(context),
                const SizedBox(height: 16),
                // Powered by Starkite Technologies
                _buildPoweredBy(context),
                const SizedBox(height: 16),
                // Privacy and security notice
                _buildPrivacyNotice(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrustHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF0A5C36).withOpacity(0.1),
            const Color(0xFF0A5C36).withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: const Color(0xFF0A5C36).withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.verified,
            size: 16,
            color: const Color(0xFF0A5C36),
          ),
          const SizedBox(width: 8),
          Text(
            'Trusted Local Services',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: const Color(0xFF0A5C36),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroIllustration(BuildContext context) {
    final size = MediaQuery.of(context).size.width * 0.75;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            const Color(0xFF0A5C36).withOpacity(0.15),
            const Color(0xFF0A5C36).withOpacity(0.05),
          ],
          center: Alignment.center,
          radius: 0.8,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A5C36).withOpacity(0.1),
            blurRadius: 30,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Stack(
        children: [
          // Animated pattern background
          Positioned.fill(
            child: CustomPaint(
              painter: _ModernPatternPainter(),
            ),
          ),
          // Main illustration with custom logo
          Center(
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF0A5C36),
                    const Color(0xFF0A5C36).withOpacity(0.8),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0A5C36).withOpacity(0.3),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Image.asset(
                  'assets/target.png',
                  fit: BoxFit.contain,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBranding(BuildContext context) {
    return Column(
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: 'Vectorkite',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  color: const Color(0xFF0A5C36),
                  fontWeight: FontWeight.w800,
                  fontSize: 42,
                ),
              ),
              TextSpan(
                text: '.',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  color: const Color(0xFFFF6B35),
                  fontWeight: FontWeight.w800,
                  fontSize: 42,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Powered by Starkite Technologies',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: const Color(0xFF4A5568),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Book. Trust. Relax.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF718096),
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }

  Widget _buildTrustStatement(BuildContext context) {
    return Column(
      children: [
        _buildBenefitCard(
          context,
          icon: Icons.search_rounded,
          title: 'Find Local Experts',
          subtitle: 'Browse verified professionals near you',
          gradientColors: [const Color(0xFFE8F5E9), const Color(0xFFF0F9F4)],
        ),
        const SizedBox(height: 12),
        _buildBenefitCard(
          context,
          icon: Icons.schedule_rounded,
          title: 'Book Instantly',
          subtitle: 'Schedule services at your convenience',
          gradientColors: [const Color(0xFFE8F5E9), const Color(0xFFF0F9F4)],
        ),
        const SizedBox(height: 12),
        _buildBenefitCard(
          context,
          icon: Icons.shield_rounded,
          title: 'Secure Payments',
          subtitle: 'Pay safely after job completion',
          gradientColors: [const Color(0xFFE8F5E9), const Color(0xFFF0F9F4)],
        ),
        const SizedBox(height: 12),
        _buildBenefitCard(
          context,
          icon: Icons.star_rounded,
          title: 'Verified Reviews',
          subtitle: 'Read real feedback from other customers',
          gradientColors: [const Color(0xFFE8F5E9), const Color(0xFFF0F9F4)],
        ),
      ],
    );
  }

  Widget _buildBenefitCard(
      BuildContext context, {
        required IconData icon,
        required String title,
        required String subtitle,
        required List<Color> gradientColors,
      }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8F5E9).withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A5C36).withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: const Color(0xFF0A5C36),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0A5C36).withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: 24,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: const Color(0xFF0A5C36),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF4A5568),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Column(
      children: [
        // Get Started Button
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              colors: [
                const Color(0xFF0A5C36),
                const Color(0xFF0A5C36).withOpacity(0.9),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A5C36).withOpacity(0.3),
                blurRadius: 15,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SignupScreen(),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              shadowColor: Colors.transparent,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Get Started',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Sign In Button
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const LoginScreen(),
                ),
              );
            },
            style: OutlinedButton.styleFrom(
              side: const BorderSide(
                color: Color(0xFF0A5C36),
                width: 2,
              ),
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              backgroundColor: Colors.white,
            ),
            child: const Text(
              'Sign In',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0A5C36),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Guest Access
        TextButton(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Browse as guest feature coming soon!'),
                backgroundColor: Color(0xFF0A5C36),
                duration: Duration(seconds: 2),
              ),
            );
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.explore_rounded,
                size: 18,
                color: const Color(0xFF4A5568),
              ),
              const SizedBox(width: 8),
              const Text(
                'Explore Services as Guest',
                style: TextStyle(
                  color: Color(0xFF4A5568),
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPoweredBy(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Powered by ',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: const Color(0xFF718096),
            ),
          ),
          Text(
            'Starkite Technologies',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: const Color(0xFF0A5C36),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.rocket_launch_rounded,
            size: 14,
            color: const Color(0xFF0A5C36),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyNotice(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Column(
        children: [
          Text(
            'Your privacy is our priority',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: const Color(0xFF718096),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: [
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const PrivacyPolicyScreen(),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Privacy Policy',
                  style: TextStyle(
                    color: Color(0xFF0A5C36),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '•',
                style: TextStyle(color: const Color(0xFF718096).withOpacity(0.5)),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const TermsOfServiceScreen(),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Terms of Service',
                  style: TextStyle(
                    color: Color(0xFF0A5C36),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '•',
                style: TextStyle(color: const Color(0xFF718096).withOpacity(0.5)),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const CookiePolicyScreen(),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Cookie Policy',
                  style: TextStyle(
                    color: Color(0xFF0A5C36),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================
// PRIVACY POLICY SCREEN
// ============================================
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Policy'),
        backgroundColor: const Color(0xFF0A5C36),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0A5C36).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.security_rounded,
                    color: const Color(0xFF0A5C36),
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'VectorKite Privacy Policy',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A5C36),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Section 1
            _buildPolicySection(
              number: '1',
              title: 'Data Controller',
              content: 'Starkite Technologies operates VectorKite and controls user data.',
            ),

            // Section 2
            _buildPolicySection(
              number: '2',
              title: 'Data We Collect',
              content: '• Name\n• Phone number\n• Email\n• Location data\n• Booking history\n• Ratings & reviews\n• Payment data (handled by third parties)',
            ),

            // Section 3
            _buildPolicySection(
              number: '3',
              title: 'Use of Data',
              content: '• Account management\n• Service matching\n• Payments & bookings\n• Security & fraud prevention\n• Customer support',
            ),

            // Section 4
            _buildPolicySection(
              number: '4',
              title: 'Data Sharing',
              content: 'We share data only with:\n• Service providers (booking-related info only)\n• Payment processors\n• Authorities if legally required\n\nWe do not sell data.',
            ),

            // Section 5
            _buildPolicySection(
              number: '5',
              title: 'Data Security',
              content: 'Reasonable technical and organizational safeguards are used.',
            ),

            // Section 6
            _buildPolicySection(
              number: '6',
              title: 'User Rights',
              content: 'Users may:\n• Access data\n• Request correction or deletion\n• Withdraw consent',
            ),

            // Section 7
            _buildPolicySection(
              number: '7',
              title: 'Location Services',
              content: 'Used only to match nearby providers. Users can disable location permissions.',
            ),

            // Section 8
            _buildPolicySection(
              number: '8',
              title: 'Children',
              content: 'Not intended for users under 18.',
            ),

            // Section 9
            _buildPolicySection(
              number: '9',
              title: 'Updates',
              content: 'Policy updates will be posted on the platform.',
            ),

            // Section 10
            _buildPolicySection(
              number: '10',
              title: 'Contact',
              content: 'Email: alexshapwa@gmail.com\nStarkite Technologies\nNamibia',
            ),

            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                'Last Updated: November 2024',
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF718096),
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPolicySection({
    required String number,
    required String title,
    required String content,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF0A5C36),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: Text(
                    number,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 40),
            child: Text(
              content,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF4A5568),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================
// TERMS OF SERVICE SCREEN
// ============================================
class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms of Service'),
        backgroundColor: const Color(0xFF0A5C36),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0A5C36).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.gavel_rounded,
                    color: const Color(0xFF0A5C36),
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'VectorKite Terms & Conditions',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A5C36),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Section 1
            _buildTermsSection(
              number: '1',
              title: 'Introduction',
              content: 'VectorKite ("the Platform") is a digital marketplace operated by Starkite Technologies, registered in the Republic of Namibia. VectorKite connects users with independent service providers such as handymen, plumbers, cleaners, and other professionals. By using the Platform, you agree to these Terms.',
            ),

            // Section 2
            _buildTermsSection(
              number: '2',
              title: 'Platform Nature',
              content: 'VectorKite does not provide services directly. All service providers are independent contractors. Starkite Technologies is not an employer, agent, or partner of service providers.',
            ),

            // Section 3
            _buildTermsSection(
              number: '3',
              title: 'Eligibility',
              content: 'You must:\n• Be 18 years or older\n• Provide accurate information\n• Use the Platform lawfully',
            ),

            // Section 4
            _buildTermsSection(
              number: '4',
              title: 'Bookings & Payments',
              content: '• Prices are shown before booking confirmation\n• Payments may be processed via third-party providers\n• VectorKite may charge a platform service fee or commission',
            ),

            // Section 5
            _buildTermsSection(
              number: '5',
              title: 'Cancellations & Refunds',
              content: '• Cancellation rules may vary per service\n• Refunds are subject to provider and platform policies',
            ),

            // Section 6
            _buildTermsSection(
              number: '6',
              title: 'Ratings & Reviews',
              content: 'Users may submit honest feedback. Fake, abusive, or misleading content may be removed.',
            ),

            // Section 7
            _buildTermsSection(
              number: '7',
              title: 'Liability Disclaimer',
              content: 'To the fullest extent permitted by Namibian law:\n• Starkite Technologies and VectorKite are not liable for service quality, damages, injuries, or losses\n• Services are used at the user\'s own risk',
            ),

            // Section 8
            _buildTermsSection(
              number: '8',
              title: 'Disputes',
              content: 'Disputes should be resolved between the user and service provider. VectorKite may assist but is not obligated to mediate.',
            ),

            // Section 9
            _buildTermsSection(
              number: '9',
              title: 'Intellectual Property',
              content: 'All platform content belongs to Starkite Technologies.',
            ),

            // Section 10
            _buildTermsSection(
              number: '10',
              title: 'Termination',
              content: 'We may suspend or terminate accounts for violations.',
            ),

            // Section 11
            _buildTermsSection(
              number: '11',
              title: 'Governing Law',
              content: 'Governed by the laws of the Republic of Namibia, including the Electronic Transactions Act, 2019.',
            ),

            // Section 12
            _buildTermsSection(
              number: '12',
              title: 'Contact',
              content: 'Email: alexshapwa@gmail.com\nStarkite Technologies\nNamibia',
            ),

            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                'By using VectorKite, you agree to these Terms of Service.',
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF718096),
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTermsSection({
    required String number,
    required String title,
    required String content,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF0A5C36),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: Text(
                    number,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 40),
            child: Text(
              content,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF4A5568),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================
// COOKIE POLICY SCREEN
// ============================================
class CookiePolicyScreen extends StatelessWidget {
  const CookiePolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cookie Policy'),
        backgroundColor: const Color(0xFF0A5C36),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0A5C36).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.cookie_rounded,
                    color: const Color(0xFF0A5C36),
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'VectorKite Cookie Policy',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A5C36),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Section 1
            _buildCookieSection(
              number: '1',
              title: 'What Are Cookies',
              content: 'Cookies are small text files that are stored on your device when you visit our website. They help us provide you with a better experience by remembering your preferences and understanding how you use our services.',
            ),

            // Section 2
            _buildCookieSection(
              number: '2',
              title: 'Types of Cookies We Use',
              content: '• Essential Cookies: Required for the website to function properly\n• Preference Cookies: Remember your settings and preferences\n• Analytics Cookies: Help us understand how visitors use our platform\n• Marketing Cookies: Used to deliver relevant advertisements',
            ),

            // Section 3
            _buildCookieSection(
              number: '3',
              title: 'Why We Use Cookies',
              content: '• To keep you signed in\n• To remember your preferences\n• To understand how our platform is used\n• To improve our services\n• To provide personalized content',
            ),

            // Section 4
            _buildCookieSection(
              number: '4',
              title: 'Third-Party Cookies',
              content: 'We may use cookies from trusted third parties for:\n• Analytics services (Google Analytics)\n• Payment processing\n• Advertising services\n• Social media features',
            ),

            // Section 5
            _buildCookieSection(
              number: '5',
              title: 'Cookie Management',
              content: 'You can control cookies through your browser settings. Most browsers allow you to:\n• Block all cookies\n• Block third-party cookies\n• Delete existing cookies\n• Set preferences for specific websites',
            ),

            // Section 6
            _buildCookieSection(
              number: '6',
              title: 'Essential Cookies',
              content: 'These cookies are necessary for the platform to function and cannot be switched off. They are usually set in response to actions you take, such as logging in or filling in forms.',
            ),

            // Section 7
            _buildCookieSection(
              number: '7',
              title: 'Performance Cookies',
              content: 'These cookies allow us to count visits and traffic sources so we can measure and improve the performance of our site. They help us know which pages are popular and how visitors move around the site.',
            ),

            // Section 8
            _buildCookieSection(
              number: '8',
              title: 'Functional Cookies',
              content: 'These cookies enable the website to provide enhanced functionality and personalization. They may be set by us or by third-party providers whose services we have added to our pages.',
            ),

            // Section 9
            _buildCookieSection(
              number: '9',
              title: 'Cookie Duration',
              content: '• Session Cookies: Expire when you close your browser\n• Persistent Cookies: Remain on your device for a set period or until you delete them',
            ),

            // Section 10
            _buildCookieSection(
              number: '10',
              title: 'Updates to Cookie Policy',
              content: 'We may update this Cookie Policy from time to time. We will notify you of any changes by posting the new Cookie Policy on this page and updating the "Last Updated" date.',
            ),

            // Section 11
            _buildCookieSection(
              number: '11',
              title: 'Contact',
              content: 'If you have questions about our Cookie Policy, contact us at:\nEmail: alexshapwa@gmail.com\nStarkite Technologies\nNamibia',
            ),

            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  const Text(
                    'By continuing to use our platform, you consent to our use of cookies as described in this policy.',
                    style: TextStyle(
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF718096),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Last Updated: November 2024',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF4A5568),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCookieSection({
    required String number,
    required String title,
    required String content,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF0A5C36),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: Text(
                    number,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 40),
            child: Text(
              content,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF4A5568),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final paint = Paint()
      ..color = const Color(0xFF0A5C36).withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Draw concentric circles
    for (int i = 1; i <= 3; i++) {
      final circleRadius = radius * (i / 4);
      canvas.drawCircle(center, circleRadius, paint);
    }

    // Draw connecting lines
    const int lines = 8;
    for (int i = 0; i < lines; i++) {
      final angle = (2 * pi / lines) * i;
      final x = center.dx + cos(angle) * radius * 0.9;
      final y = center.dy + sin(angle) * radius * 0.9;

      final linePaint = Paint()
        ..color = const Color(0xFF0A5C36).withOpacity(0.15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(center, Offset(x, y), linePaint);
    }

    // Draw small dots at intersections
    final dotPaint = Paint()
      ..color = const Color(0xFF0A5C36).withOpacity(0.3)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < lines; i++) {
      for (int j = 1; j <= 3; j++) {
        final angle = (2 * pi / lines) * i;
        final dotRadius = radius * (j / 4);
        final x = center.dx + cos(angle) * dotRadius;
        final y = center.dy + sin(angle) * dotRadius;

        canvas.drawCircle(Offset(x, y), 2, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}