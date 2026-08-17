import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'dart:io';

/// Creates a page route that supports swipe-to-go-back gesture on both iOS and Android.
/// 
/// On iOS: Returns a CupertinoPageRoute with native swipe-back support.
/// On Android: Returns a custom MaterialPageRoute with edge-swipe gesture support.
/// 
/// Usage:
/// ```dart
/// Navigator.push(
///   context,
///   SwipeablePageRoute.create(
///     builder: (context) => MyPage(),
///   ),
/// );
/// ```
class SwipeablePageRoute {
  /// Factory method that returns the appropriate route type for the platform
  static PageRoute<T> create<T>({
    required WidgetBuilder builder,
    bool fullscreenDialog = false,
    RouteSettings? settings,
  }) {
    if (Platform.isIOS) {
      // iOS: Use CupertinoPageRoute which has native swipe-back support
      return CupertinoPageRoute<T>(
        builder: builder,
        fullscreenDialog: fullscreenDialog,
        settings: settings,
      );
    } else {
      // Android: Use custom route with swipe gesture support
      return _AndroidSwipeablePageRoute<T>(
        builder: builder,
        fullscreenDialog: fullscreenDialog,
        settings: settings,
      );
    }
  }
}

/// Custom MaterialPageRoute for Android with swipe-back gesture support
class _AndroidSwipeablePageRoute<T> extends MaterialPageRoute<T> {
  _AndroidSwipeablePageRoute({
    required super.builder,
    super.fullscreenDialog,
    super.settings,
  });

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Use standard Material slide transition
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(1.0, 0.0),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: animation,
        curve: Curves.easeOut,
      )),
      child: _SwipeablePageWrapper(
        animation: animation,
        child: child,
      ),
    );
  }
}

/// Wrapper widget that adds swipe-back gesture detection for Android
class _SwipeablePageWrapper extends StatefulWidget {
  final Animation<double> animation;
  final Widget child;

  const _SwipeablePageWrapper({
    required this.animation,
    required this.child,
  });

  @override
  State<_SwipeablePageWrapper> createState() => _SwipeablePageWrapperState();
}

class _SwipeablePageWrapperState extends State<_SwipeablePageWrapper> {
  double _dragOffset = 0.0;
  bool _isDragging = false;
  static const double _swipeThreshold = 0.25; // 25% of screen width
  static const double _edgeWidth = 32.0; // Edge detection width in pixels
  static const double _minVelocity = 300.0; // Minimum velocity to trigger pop

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final dragProgress = (_dragOffset / screenWidth).clamp(0.0, 1.0);

    return GestureDetector(
      // Use behavior: HitTestBehavior.translucent to allow child gestures to work
      // This ensures horizontal scrolling widgets inside the page still work
      behavior: HitTestBehavior.translucent,
      // Only detect horizontal drags from the left edge
      onHorizontalDragStart: (details) {
        // Only start if drag begins near the left edge and Navigator can pop
        if (details.localPosition.dx < _edgeWidth && Navigator.canPop(context)) {
          setState(() {
            _isDragging = true;
            _dragOffset = 0.0;
          });
        }
      },
      onHorizontalDragUpdate: (details) {
        if (_isDragging) {
          // Only allow rightward swipes (positive delta) for going back
          if (details.delta.dx > 0) {
            setState(() {
              _dragOffset = (_dragOffset + details.delta.dx).clamp(0.0, screenWidth);
            });
          } else if (details.delta.dx < -5 && _dragOffset > 0) {
            // If user swipes left while dragging, cancel the gesture
            setState(() {
              _dragOffset = 0.0;
              _isDragging = false;
            });
          }
        }
      },
      onHorizontalDragEnd: (details) {
        if (_isDragging) {
          final velocity = details.velocity.pixelsPerSecond.dx;
          final shouldPop = dragProgress > _swipeThreshold || velocity > _minVelocity;

          if (shouldPop && Navigator.canPop(context)) {
            Navigator.of(context).pop();
          } else {
            // Animate back to original position
            setState(() {
              _dragOffset = 0.0;
              _isDragging = false;
            });
          }
        }
      },
      onHorizontalDragCancel: () {
        setState(() {
          _dragOffset = 0.0;
          _isDragging = false;
        });
      },
      child: AnimatedContainer(
        duration: _isDragging ? Duration.zero : const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(_dragOffset, 0, 0),
        child: Stack(
          children: [
            // Current page with slight opacity change during drag
            Opacity(
              opacity: 1.0 - (dragProgress * 0.15).clamp(0.0, 0.15),
              child: widget.child,
            ),
            // Subtle shadow effect during drag to show previous page
            if (_isDragging && _dragOffset > 0)
              Positioned(
                left: -screenWidth + _dragOffset,
                top: 0,
                bottom: 0,
                width: screenWidth,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.black.withValues(alpha: 0.08 * (1 - dragProgress)),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

