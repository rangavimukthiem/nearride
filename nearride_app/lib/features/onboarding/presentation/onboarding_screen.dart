import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  static const preferenceKey = 'onboarding_complete';

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final controller = PageController();
  int page = 0;

  static const pages = <_OnboardingPage>[
    _OnboardingPage(
      tag: 'Discover Nearby',
      icon: Icons.near_me_outlined,
      title: 'Find a ride nearby',
      description:
          'Discover cars, vans, three-wheelers, bikes and more around you. Filter by vehicle type and adjust your search radius.',
      accent: Color(0xFFD7F2E9),
    ),
    _OnboardingPage(
      tag: 'Direct Contact',
      icon: Icons.verified_user_outlined,
      title: 'Connect with confidence',
      description:
          'Explore clear specs, save favourite options and call or WhatsApp independent providers directly to confirm your trip.',
      accent: Color(0xFFFFE9C7),
    ),
    _OnboardingPage(
      tag: 'For Providers',
      icon: Icons.add_road_outlined,
      title: 'List your vehicle',
      description:
          'Have a vehicle or driving service? Publish your listing in minutes and switch between Online and Busy anytime.',
      accent: Color(0xFFDFE8FF),
    ),
  ];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(OnboardingScreen.preferenceKey, true);
    if (mounted) context.go('/');
  }

  void next() {
    if (page == pages.length - 1) {
      finish();
      return;
    }
    controller.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.route,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'NearRide',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                  ),
                  const Spacer(),
                  TextButton(onPressed: finish, child: const Text('Skip')),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: controller,
                itemCount: pages.length,
                onPageChanged: (value) => setState(() => page = value),
                itemBuilder: (context, index) => _PageContent(pages[index]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                pages.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: index == page ? 28 : 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color:
                        index == page ? colors.primary : colors.outlineVariant,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: next,
                  icon: Icon(page == pages.length - 1
                      ? Icons.check
                      : Icons.arrow_forward),
                  label: Text(page == pages.length - 1
                      ? 'Start exploring'
                      : 'Continue'),
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'By continuing, you agree to our ',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.mutedInk),
                ),
                TextButton(
                  onPressed: () => context.push('/terms'),
                  child: const Text('Terms'),
                ),
                const Text(
                  'and',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.mutedInk),
                ),
                TextButton(
                  onPressed: () => context.push('/privacy'),
                  child: const Text('Privacy Policy'),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _PageContent extends StatelessWidget {
  const _PageContent(this.page);

  final _OnboardingPage page;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 224,
              height: 224,
              decoration: BoxDecoration(
                color: page.accent.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    color: page.accent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    page.icon,
                    size: 82,
                    color: AppTheme.primaryDark,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 36),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.primarySoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                page.tag,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              page.title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              page.description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.5,
                    color: AppTheme.mutedInk,
                  ),
            ),
          ],
        ),
      );
}

class _OnboardingPage {
  const _OnboardingPage({
    required this.tag,
    required this.icon,
    required this.title,
    required this.description,
    required this.accent,
  });

  final String tag;
  final IconData icon;
  final String title;
  final String description;
  final Color accent;
}
