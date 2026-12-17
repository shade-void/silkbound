import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/splash_screen.dart';
import 'services/library.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Cover thumbnails add up fast on a phone. Same cap that fixed Silkharp's
  // album-art memory growth.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 40 << 20;

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await Library.instance.init();

  runApp(const SilkboundApp());
}

class SilkboundApp extends StatelessWidget {
  const SilkboundApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Silkbound',
      debugShowCheckedModeBanner: false,
      theme: buildSilkboundTheme(),
      home: const SplashScreen(),
    );
  }
}
