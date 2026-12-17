import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/motes.dart';
import 'library_screen.dart';

/// The seal surfacing out of the dark, then handing off to the library.
///
/// Purely presentational — the library is already loaded by the time this
/// builds, so nothing here is blocking. Tap to skip.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _sealFade;
  late final Animation<double> _sealScale;
  late final Animation<double> _titleFade;

  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    // The seal rises first, the name settles under it a beat later.
    _sealFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.05, 0.45, curve: Curves.easeOut),
    );

    _sealScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.05, 0.7, curve: Curves.easeOutCubic),
      ),
    );

    _titleFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.35, 0.75, curve: Curves.easeOut),
    );

    _controller.forward().whenComplete(_go);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go() {
    if (_leaving || !mounted) return;
    _leaving = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 650),
        pageBuilder: (_, _, _) => const LibraryScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Silk.black,
      body: GestureDetector(
        onTap: _go,
        behavior: HitTestBehavior.opaque,
        child: MoteField(
          count: 18,
          maxRadius: 3.0,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FadeTransition(
                  opacity: _sealFade,
                  child: ScaleTransition(
                    scale: _sealScale,
                    child: Image.asset(
                      'assets/icon/ic_foreground.png',
                      width: 190,
                      height: 190,
                      cacheWidth: 380,
                      // A visible fallback, not an empty box: if the asset
                      // fails to load we want to SEE that, rather than have it
                      // look identical to a layout problem.
                      errorBuilder: (_, _, _) => Container(
                        width: 190,
                        height: 190,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Silk.chromeDim, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'NO ASSET',
                          style: TextStyle(
                            fontFamily: 'Cinzel',
                            fontSize: 13,
                            letterSpacing: 2,
                            color: Silk.chromeDim,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FadeTransition(
                  opacity: _titleFade,
                  child: const Text(
                    'SILKBOUND',
                    style: TextStyle(
                      fontFamily: 'Cinzel',
                      fontSize: 22,
                      letterSpacing: 7.0,
                      color: Silk.chromeBright,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
