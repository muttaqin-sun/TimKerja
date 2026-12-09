import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/app_preferences.dart';
import '../services/remember_me_storage.dart';
import '../theme/app_theme.dart';
import '../widgets/curved_header.dart';
import '../widgets/timkerja_logo.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/google_icon.dart';
import 'sign_up_screen.dart';
import 'splash_screen.dart';
import 'main_navigation_screen.dart';
import '../data/app_data.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _rememberMe = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _isResetLoading = false;
  bool _isManualLogin = false;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _loadSavedLoginPreferences();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((
      data,
    ) async {
      // Abaikan jika proses login berasal dari form manual atau layar tidak aktif
      if (_isManualLogin ||
          !mounted ||
          !(ModalRoute.of(context)?.isCurrent ?? false)) {
        return;
      }

      if (data.event == AuthChangeEvent.signedIn && data.session != null) {
        setState(() => _isGoogleLoading = true);
        final userId = data.session!.user.id;
        await AppDataController.instance.loadUserProfile(userId);
        await AppDataController.instance.loadUserBoards(userId);
        if (!mounted) return;
        setState(() => _isGoogleLoading = false);

        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
          (route) => false,
        );
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedLoginPreferences() async {
    final rememberMe = await AppPreferences.getBool(
      AppPreferences.rememberMeKey,
      defaultValue: true,
    );
    final savedEmail = await AppPreferences.getString(
      AppPreferences.savedEmailKey,
    );

    if (!mounted) return;
    setState(() {
      _rememberMe = rememberMe;
      if (savedEmail != null && savedEmail.isNotEmpty) {
        _emailController.text = savedEmail;
      }
    });
  }

  Future<void> _setRememberMe(bool value) async {
    setState(() => _rememberMe = value);

    final storage = RememberMeLocalStorage.instance;
    if (storage != null) {
      await storage.setRememberSession(value);
    }
    await AppPreferences.setBool(AppPreferences.rememberMeKey, value);
    if (!value) {
      await AppPreferences.remove(AppPreferences.savedEmailKey);
    }
  }

  Future<void> _persistRememberedEmail(String email) async {
    await AppPreferences.setBool(AppPreferences.rememberMeKey, _rememberMe);
    if (_rememberMe) {
      await AppPreferences.setString(AppPreferences.savedEmailKey, email);
    } else {
      await AppPreferences.remove(AppPreferences.savedEmailKey);
    }
  }

  Future<void> _handleForgotPassword() async {
    if (_isResetLoading) return;

    final controller = TextEditingController(
      text: _emailController.text.trim(),
    );
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
          title: Text('Reset Kata Sandi', style: AppTextStyles.sectionTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Masukkan email akun Anda. Kami akan mengirim tautan untuk mengatur ulang kata sandi.',
                style: AppTextStyles.cardSubtitle.copyWith(height: 1.4),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                style: AppTextStyles.inputText,
                decoration: const InputDecoration(hintText: 'Alamat email'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Kirim'),
            ),
          ],
        );
      },
    );
    controller.dispose();

    if (email == null || email.isEmpty) return;
    if (!email.contains('@') || !email.contains('.')) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan alamat email yang valid.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isResetLoading = true);
    try {
      await AuthService.resetPassword(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tautan reset kata sandi telah dikirim ke $email. '
            'Cek kotak masuk atau folder spam.',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengirim tautan reset. Coba lagi.'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isResetLoading = false);
    }
  }

  void _handleSignIn() async {
    if (_formKey.currentState?.validate() ?? false) {
      final email = _emailController.text.trim();

      // Terapkan preferensi "Ingat saya" sebelum Supabase menyimpan sesi.
      final storage = RememberMeLocalStorage.instance;
      if (storage != null) {
        storage.rememberSession = _rememberMe;
      }
      await _persistRememberedEmail(email);

      setState(() {
        _isLoading = true;
        _isManualLogin = true;
      });
      try {
        await AuthService.signIn(
          email: email,
          password: _passwordController.text.trim(),
        );

        // Muat profil dan board setelah login sukses
        final userId = AuthService.currentUser!.id;
        await AppDataController.instance.loadUserProfile(userId);
        await AppDataController.instance.loadUserBoards(userId);
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _isManualLogin = false;
        });

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
        );
      } on AuthException catch (e) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _isManualLogin = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
        );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _isManualLogin = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal login. Periksa email & password Anda.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    final storage = RememberMeLocalStorage.instance;
    if (storage != null) {
      storage.rememberSession = _rememberMe;
    }
    await AppPreferences.setBool(AppPreferences.rememberMeKey, _rememberMe);

    setState(() {
      _isGoogleLoading = true;
      _isManualLogin = false;
    });
    try {
      await AuthService.signInWithGoogle();
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _isGoogleLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isGoogleLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal membuka login Google. Coba lagi.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          const BottomDecorativeWaves(),
          SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  CurvedAuthHeader(
                    height: 100,
                    onBack: () {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (context) => const SplashScreen(),
                        ),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        const TimkerjaBrandedLogo(
                          iconSize: 58,
                          isDarkText: true,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Selamat datang kembali!\nLogin untuk melanjutkan ke akun Anda.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                        const SizedBox(height: 28),
                        Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CustomTextField(
                                controller: _emailController,
                                hintText: 'Email',
                                prefixIcon: Icons.mail_outline_rounded,
                                keyboardType: TextInputType.emailAddress,
                              ),
                              const SizedBox(height: 16),
                              CustomTextField(
                                controller: _passwordController,
                                hintText: 'Password',
                                prefixIcon: Icons.lock_outline_rounded,
                                isPassword: true,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      SizedBox(
                                        height: 24,
                                        width: 24,
                                        child: Checkbox(
                                          value: _rememberMe,
                                          activeColor: AppColors.primary,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          onChanged: (val) =>
                                              _setRememberMe(val ?? false),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'Ingat saya',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                  GestureDetector(
                                    onTap: _isResetLoading
                                        ? null
                                        : _handleForgotPassword,
                                    behavior: HitTestBehavior.opaque,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        _isResetLoading
                                            ? 'Mengirim...'
                                            : 'Lupa password?',
                                        style: const TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              ElevatedButton(
                                onPressed: (_isLoading || _isGoogleLoading)
                                    ? null
                                    : _handleSignIn,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                  elevation: 0,
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2.5,
                                        ),
                                      )
                                    : const Text(
                                        'Masuk',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      color: AppColors.borderLight,
                                      thickness: 1,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: Text(
                                      'ATAU',
                                      style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: AppColors.borderLight,
                                      thickness: 1,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              OutlinedButton(
                                onPressed: (_isLoading || _isGoogleLoading)
                                    ? null
                                    : _handleGoogleSignIn,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  side: BorderSide(
                                    color: AppColors.borderLight,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                ),
                                child: _isGoogleLoading
                                    ? SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          color: AppColors.primary,
                                          strokeWidth: 2.5,
                                        ),
                                      )
                                    : Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const GoogleIcon(size: 18),
                                          const SizedBox(width: 10),
                                          Text(
                                            'Lanjut dengan Google',
                                            style: TextStyle(
                                              color: AppColors.textPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                              const SizedBox(height: 28),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text(
                                    'Belum punya akun? ',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                  GestureDetector(
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const SignUpScreen(),
                                      ),
                                    ),
                                    child: const Text(
                                      'Daftar',
                                      style: TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 36),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
