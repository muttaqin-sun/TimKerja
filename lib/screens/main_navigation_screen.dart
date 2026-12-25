import 'package:flutter/material.dart';

import '../data/app_data.dart';
import '../theme/app_theme.dart';
import 'home_tab.dart';
import 'tasks_tab.dart';
import 'notifications_tab.dart';
import 'profile_tab.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = AppDataController.instance.currentNavIndex.value;
    AppDataController.instance.currentNavIndex.addListener(
      _onExternalTabChange,
    );
    _ensureInitialDataLoaded();
  }

  void _onExternalTabChange() {
    final index = AppDataController.instance.currentNavIndex.value;
    if (!mounted || index == _currentIndex) return;

    setState(() {
      _currentIndex = index;
    });
  }

  Future<void> _ensureInitialDataLoaded() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return;

    if (AppDataController.instance.currentUserProfile['id'] == null) {
      await AppDataController.instance.loadUserProfile(uid);
    }
    if (AppDataController.instance.boards.isEmpty ||
        AppDataController.instance.tasks.isEmpty) {
      await AppDataController.instance.loadUserBoards(uid);
    }
  }

  @override
  void dispose() {
    AppDataController.instance.currentNavIndex.removeListener(
      _onExternalTabChange,
    );
    super.dispose();
  }

  /// Ikon notifikasi dengan titik merah saat ada notifikasi belum dibaca.
  Widget _buildNotificationIcon(IconData icon) {
    return ListenableBuilder(
      listenable: AppDataController.instance,
      builder: (context, _) {
        final hasUnread = AppDataController.instance.notifications.any(
          (n) => n['isRead'] != true,
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icon),
            if (hasUnread)
              Positioned(
                top: -2,
                right: -4,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.error,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppThemeController.instance,
      builder: (context, _) {
        // Buat list tabs di DALAM builder TANPA keyword const
        // agar setiap kali tema berganti, widget benar-benar dibuat ulang
        final tabs = [HomeTab(), TasksTab(), NotificationsTab(), ProfileTab()];

        return Scaffold(
          body: IndexedStack(index: _currentIndex, children: tabs),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: AppColors.surface, // Akan langsung membaca warna baru
              border: Border(
                top: BorderSide(color: AppColors.borderLight, width: 1),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 10,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) {
                setState(() {
                  _currentIndex = index;
                });
                AppDataController.instance.currentNavIndex.value = index;
              },
              type: BottomNavigationBarType.fixed,
              backgroundColor: AppColors.surface,
              elevation: 0,
              selectedItemColor: AppColors.primary,
              unselectedItemColor: AppColors.textMuted,
              selectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
              items: [
                const BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  activeIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.check_box_outlined),
                  activeIcon: Icon(Icons.check_box_rounded),
                  label: 'Task',
                ),
                BottomNavigationBarItem(
                  icon: _buildNotificationIcon(Icons.notifications_outlined),
                  activeIcon: _buildNotificationIcon(
                    Icons.notifications_rounded,
                  ),
                  label: 'Notification',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline_rounded),
                  activeIcon: Icon(Icons.person_rounded),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
