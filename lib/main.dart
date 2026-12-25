import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';
import 'screens/main_navigation_screen.dart';
import 'data/app_data.dart';
import 'services/app_preferences.dart';
import 'services/remember_me_storage.dart';

const String supabaseUrl = 'https://fftzlawppqwltagfgtxu.supabase.co';
const String supabasePublishableKey =
    'sb_publishable_D7oMJI_u9Q46ogTu_7b0LQ_6ulGzdgx';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preferensi lokal: tema & pilihan "Ingat saya" harus siap sebelum
  // Supabase diinisialisasi agar sesi bisa dipulihkan/diabaikan dengan tepat.
  await AppPreferences.init();
  await AppThemeController.instance.loadSavedThemeMode();
  await AppThemeController.instance.loadSavedTextSize();

  final storage = RememberMeLocalStorage(
    persistSessionKey:
        'sb-${Uri.parse(supabaseUrl).host.split('.').first}-auth-token',
    rememberSession: AppPreferences.rememberMe,
  );
  RememberMeLocalStorage.instance = storage;

  // Inisialisasi Supabase Client
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    authOptions: FlutterAuthClientOptions(localStorage: storage),
  );

  // Jika ada sesi login aktif, muat data profil user & board sebelum aplikasi tampil
  final currentUser = Supabase.instance.client.auth.currentUser;
  if (currentUser != null) {
    await AppDataController.instance.loadUserProfile(currentUser.id);
    await AppDataController.instance.loadUserBoards(currentUser.id);
  }

  runApp(const TimkerjaApp());
}

// Client global untuk diakses dengan mudah di mana saja
final supabase = Supabase.instance.client;

class TimkerjaApp extends StatelessWidget {
  const TimkerjaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppThemeController.instance,
      builder: (context, _) {
        final isDark = AppThemeController.instance.isDarkMode;
        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: isDark
                ? Brightness.light
                : Brightness.dark,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          ),
        );

        final session = supabase.auth.currentSession;

        return MaterialApp(
          title: 'Timkerja',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: AppThemeController.instance.themeMode,
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(
                  AppThemeController.instance.textScaleFactor,
                ),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: session != null
              ? const MainNavigationScreen()
              : const SplashScreen(),
        );
      },
    );
  }
}
