// lib/main.dart
// SETUP:
// 1. Syncfusion free license -> https://syncfusion.com/products/communitylicense
//    Paste your key in _syncfusionKey below
// 2. iLovePDF free API key -> https://developer.ilovepdf.com
//    Paste your key in lib/core/services/convert_service.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// FIX: SyncfusionLicense lives in syncfusion_flutter_core, NOT
// syncfusion_flutter_pdf. Importing it from pdf.dart does not compile
// ("Undefined name 'SyncfusionLicense'"). syncfusion_flutter_core is
// already resolved as a transitive dependency of syncfusion_flutter_pdf
// (see pubspec.yaml / pubspec.lock), so this import is safe.
import 'package:syncfusion_flutter_core/core.dart';
import 'features/home/home_screen.dart';
import 'shared/theme/app_theme.dart';

const String _syncfusionKey = '853325';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SyncfusionLicense.registerLicense(_syncfusionKey);
  runApp(const ProviderScope(child: PdfToolApp()));
}

class PdfToolApp extends StatelessWidget {
  const PdfToolApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PDF Tool',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: const HomeScreen(),
  );
}
