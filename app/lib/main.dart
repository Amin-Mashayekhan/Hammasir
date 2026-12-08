import 'package:flutter/material.dart';
import 'package:hammasir/platform/services.dart';
import 'package:lm_app/lm_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppCore core;
  try {
    core = await AppCore.open(await createPlatformServices());
  } on Object catch (error, stack) {
    // The device refused something the app cannot work without (its own
    // storage, the key store). Say so instead of showing an empty window.
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'hammasir',
        context: ErrorDescription('while opening the app'),
      ),
    );
    runApp(const StartupFailedApp());
    return;
  }
  runApp(HammasirApp(core: core));
}

/// Shown when the app could not open its own data. In every language the
/// app has, because the chosen language is part of the data that could not
/// be read.
class StartupFailedApp extends StatelessWidget {
  const StartupFailedApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 48),
                SizedBox(height: 16),
                Text(
                  'برنامه نتوانست داده‌های خودش را روی این دستگاه باز کند. '
                  'برنامه را ببندید و دوباره باز کنید.',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                ),
                SizedBox(height: 12),
                Text(
                  'تعذّر على التطبيق فتح بياناته على هذا الجهاز. '
                  'أغلقه ثم افتحه من جديد.',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                ),
                SizedBox(height: 12),
                Text(
                  'The app could not open its own data on this device. '
                  'Close it and open it again.',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
