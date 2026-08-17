import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'dart:ui';
import 'dart:async';
import 'dart:math' as math;
import 'package:url_launcher/url_launcher.dart';

import 'config/api.dart';
import 'nutritionist/nutritionist_login.dart';
import 'patient/patient_login.dart';
import 'utils/swipeable_page_route.dart';

class RolePage extends StatefulWidget {
  const RolePage({super.key});

  @override
  State<RolePage> createState() => _RolePageState();
}

class _RolePageState extends State<RolePage> with TickerProviderStateMixin {
  late final PageController _pageController;
  late final AnimationController _blobAnimController;
  late final AnimationController _scaleAnimController;

  Timer? _autoSwipeTimer;
  double _page = 0.0;
  int _currentIndex = 0;
  bool _isUserInteracting = false;

  final List<OnboardingRole> roles = [
    OnboardingRole(
      name: 'Patient',
      subtitle: 'Track your glucose, meals, and daily progress with ease.',
      gradientColors: [Color(0xFF3B8DFF), Color(0xFF4BC1FF), Color(0xFF9FF7FF)],
      imageAsset: 'assets/images/patient_role.png',
      blobColor: Color(0xFF4BC1FF).withValues(alpha: 0.5),
    ),
    OnboardingRole(
      name: 'Nutritionist',
      subtitle:
          'Guide patients with personalized meal plans and nutrition insights.',
      gradientColors: [Color(0xFF16C68C), Color(0xFF45E6AE), Color(0xFFA8FFD7)],
      imageAsset: 'assets/images/nutritionist_role.png',
      blobColor: Color(0xFF16C68C).withValues(alpha: 0.5),
    ),
    OnboardingRole(
      name: 'Admin',
      subtitle:
          'Manage users, monitor activities, and support the system operations.',
      gradientColors: [Color(0xFF7B5CFF), Color(0xFF9E7BFF), Color(0xFFE4D9FF)],
      imageAsset: 'assets/images/admin_role.png',
      blobColor: Color(0xFF7B5CFF).withValues(alpha: 0.5),
    ),
  ];

  @override
  void initState() {
    super.initState();

    _pageController = PageController();

    _blobAnimController = AnimationController(
      vsync: this,
      duration: Duration(seconds: 12),
    );

    _scaleAnimController = AnimationController(
      vsync: this,
      duration: Duration(seconds: 3),
    );

    _pageController.addListener(() {
      setState(() {
        _page = _pageController.page ?? 0.0;
        _currentIndex = _page.round();
      });
    });

    // Delay animations to let the page render first (prevents frame drops)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _blobAnimController.repeat(reverse: true);
        _scaleAnimController.repeat(reverse: true);
        _startAutoSwipe();
      }
    });
  }

  void _startAutoSwipe() {
    _autoSwipeTimer?.cancel();
    _autoSwipeTimer = Timer.periodic(Duration(seconds: 10), (timer) {
      if (!_isUserInteracting && mounted) {
        final nextIndex = (_currentIndex + 1) % roles.length;
        _pageController.animateToPage(
          nextIndex,
          duration: Duration(milliseconds: 800),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  void _onUserInteraction() {
    _isUserInteracting = true;
    _autoSwipeTimer?.cancel();
    Future.delayed(Duration(seconds: 15), () {
      if (mounted) {
        _isUserInteracting = false;
        _startAutoSwipe();
      }
    });
  }

  @override
  void dispose() {
    _autoSwipeTimer?.cancel();
    _pageController.dispose();
    _blobAnimController.dispose();
    _scaleAnimController.dispose();
    super.dispose();
  }

  void _onRoleSelected(int index) {
    final role = roles[index];
    if (role.name == 'Admin') {
      _launchAdminWebsite();
    } else {
      _navigateToRole(role);
    }
  }

  Future<void> _launchAdminWebsite() async {
    // Uses ApiConfig to get correct URL (production or local IP)
    final url = ApiConfig.adminUrl;
    final uri = Uri.parse(url);

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not open Admin Dashboard'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error launching URL: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _navigateToRole(OnboardingRole role) {
    switch (role.name) {
      case 'Patient':
        Navigator.push(
          context,
          SwipeablePageRoute.create(builder: (_) => const PatientLoginPage()),
        );
        break;

      case 'Nutritionist':
        Navigator.push(
          context,
          SwipeablePageRoute.create(builder: (_) => const NutritionistLoginPage()),
        );
        break;

      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Navigating to ${role.name}...'),
            backgroundColor: role.gradientColors[1],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // Background gradient
            AnimatedBuilder(
              animation: _blobAnimController,
              builder: (context, _) {
                final currentRole = roles[_currentIndex];

                return Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: currentRole.gradientColors,
                    ),
                  ),
                );
              },
            ),

            // Vignette overlay
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.45),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.45),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),

            // PageView
            GestureDetector(
              onPanStart: (_) => _onUserInteraction(),
              onTapDown: (_) => _onUserInteraction(),
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentIndex = index;
                  });
                },
                itemCount: roles.length,
                itemBuilder: (context, index) {
                  final delta = _page - index;
                  return _OnboardingScreen(
                    role: roles[index],
                    parallaxOffset: delta * 120,
                    pageDistance: delta
                        .abs(), // Pass distance for zoom calculation
                    isActive: index == _currentIndex,
                    blobController: _blobAnimController,
                    scaleController: _scaleAnimController,
                    onSelect: () => _onRoleSelected(index),
                  );
                },
              ),
            ),

            // Header
            Positioned(top: 40, left: 0, right: 0, child: _FixedHeader()),

            // Progress dots
            Positioned(
              bottom: 100,
              left: 0,
              right: 0,
              child: _ProgressDots(
                count: roles.length,
                currentIndex: _currentIndex,
                pagePosition: _page,
                onDotTap: (i) {
                  _pageController.animateToPage(
                    i,
                    duration: Duration(milliseconds: 380),
                    curve: Curves.easeInOutCubic,
                  );
                },
              ),
            ),

            // Button
            Positioned(
              bottom: 20,
              left: 24,
              right: 24,
              child: AnimatedBuilder(
                animation: _scaleAnimController,
                builder: (_, _) {
                  final scale =
                      1 +
                      math.sin(_scaleAnimController.value * math.pi * 2) * 0.03;
                  return Transform.scale(
                    scale: scale,
                    child: _IOSButton(
                      onPressed: () => _onRoleSelected(_currentIndex),
                      text: "Select This Role",
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OnboardingRole {
  final String name;
  final String subtitle;
  final List<Color> gradientColors;
  final String imageAsset;
  final Color blobColor;

  OnboardingRole({
    required this.name,
    required this.subtitle,
    required this.gradientColors,
    required this.imageAsset,
    required this.blobColor,
  });
}

class _OnboardingScreen extends StatefulWidget {
  final OnboardingRole role;
  final double parallaxOffset;
  final double pageDistance;
  final bool isActive;
  final AnimationController blobController;
  final AnimationController scaleController;
  final VoidCallback onSelect;

  const _OnboardingScreen({
    required this.role,
    required this.parallaxOffset,
    required this.pageDistance,
    required this.isActive,
    required this.blobController,
    required this.scaleController,
    required this.onSelect,
  });

  @override
  State<_OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<_OnboardingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 700),
    );

    _fade = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );

    _slide = Tween(begin: Offset(0, 0.15), end: Offset.zero).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOutCubic),
    );

    if (widget.isActive) _fadeController.forward();
  }

  @override
  void didUpdateWidget(covariant _OnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isActive && !oldWidget.isActive) {
      _fadeController.forward();
    } else if (!widget.isActive && oldWidget.isActive) {
      _fadeController.reverse();
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Stack(
      children: [
        // moving blobs
        AnimatedBuilder(
          animation: widget.blobController,
          builder: (_, _) {
            final t = widget.blobController.value;

            return Stack(
              children: [
                _IOSBlob(
                  color: widget.role.blobColor.withValues(alpha: 0.9),
                  size: size.width * 0.9,
                  dx: -size.width * 0.2 + (t * 30),
                  dy: size.height * 0.08 + (t * 20),
                ),
                _IOSBlob(
                  color: widget.role.blobColor.withValues(alpha: 0.5),
                  size: size.width * 0.7,
                  dx: size.width * 0.3 + (t * -40),
                  dy: size.height * 0.4 + (t * 35),
                ),
              ],
            );
          },
        ),

        // main layout
        LayoutBuilder(
          builder: (context, constraints) {
            final bool isSmall = constraints.maxHeight < 700;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                isSmall ? 140 : 150,
                24,
                isSmall ? 140 : 150,
              ),
              child: Column(
                children: [
                  // ===============================
                  // ⭐ FIXED BIG CAPSULE IMAGE HERE
                  // ===============================
                  Flexible(
                    flex: 6,
                    child: FadeTransition(
                      opacity: _fade,
                      child: SlideTransition(
                        position: _slide,
                        child: Transform.translate(
                          offset: Offset(widget.parallaxOffset, 0),
                          child: Center(
                            child: Builder(
                              builder: (context) {
                                // Calculate zoom based on page distance
                                // When active (distance = 0), scale = 1.0 (zoomed in)
                                // When swiping away, scale decreases (zooms out)
                                final scale =
                                    (1.0 - (widget.pageDistance * 0.25)).clamp(
                                      0.75,
                                      1.0,
                                    );

                                return Transform.scale(
                                  scale: scale,
                                  child: Container(
                                    width: constraints.maxWidth * 0.78,
                                    height: constraints.maxHeight * 0.60,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        constraints.maxWidth * 0.40,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.25),
                                          blurRadius: 40,
                                          spreadRadius: 6,
                                          offset: Offset(0, 20),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        constraints.maxWidth * 0.40,
                                      ),
                                      child: Image.asset(
                                        widget.role.imageAsset,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: isSmall ? 24 : 32),

                  // text content
                  Flexible(
                    flex: 4,
                    child: FadeTransition(
                      opacity: _fade,
                      child: SlideTransition(
                        position: _slide,
                        child: SingleChildScrollView(
                          physics: const NeverScrollableScrollPhysics(),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.role.name,
                                style: TextStyle(
                                  fontSize: isSmall ? 30 : 34,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.8,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                              SizedBox(height: 8),
                              Text(
                                widget.role.subtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: isSmall ? 15 : 16,
                                  color: Colors.white.withValues(alpha: 0.85),
                                  height: 1.5,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

// Blobs
class _IOSBlob extends StatelessWidget {
  final Color color;
  final double size;
  final double dx;
  final double dy;

  const _IOSBlob({
    required this.color,
    required this.size,
    required this.dx,
    required this.dy,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: dx,
      top: dy,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

class _FixedHeader extends StatelessWidget {
  const _FixedHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'Welcome to GlucoWise',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            color: Colors.white.withValues(alpha: 0.95),
            letterSpacing: -0.8,
          ),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: 6),
        Text(
          'Your personal wellness companion',
          style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: 0.75)),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _ProgressDots extends StatelessWidget {
  final int count;
  final int currentIndex;
  final double pagePosition;
  final ValueChanged<int> onDotTap;

  const _ProgressDots({
    required this.count,
    required this.currentIndex,
    required this.pagePosition,
    required this.onDotTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final distance = (pagePosition - i).abs();
        final t = (1.0 - distance).clamp(0.0, 1.0);
        final eased = Curves.easeOutCubic.transform(t);
        final width = 8 + eased * 10;
        final height = 8 + eased * 2;

        return GestureDetector(
          onTap: () => onDotTap(i),
          child: AnimatedContainer(
            duration: Duration(milliseconds: 220),
            margin: EdgeInsets.symmetric(horizontal: 4),
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.4 + eased * 0.6),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        );
      }),
    );
  }
}

class _IOSButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String text;

  const _IOSButton({required this.onPressed, required this.text});

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      onPressed: onPressed,
      padding: EdgeInsets.symmetric(vertical: 16),
      borderRadius: BorderRadius.circular(30), // More curved/rounded
      color: Colors.white,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: Color(0xFF111111),
        ),
      ),
    );
  }
}
