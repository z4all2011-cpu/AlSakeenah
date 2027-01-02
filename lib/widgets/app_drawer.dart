import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../screens/adhkar_screen.dart';
import '../screens/downloads_manager_screen.dart';
import '../screens/group_khatmah_list_screen.dart';
import '../screens/mushaf_screen.dart';
import '../screens/prayer_times_screen.dart';
import '../screens/qibla_screen.dart';
import '../screens/recitations_screen.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import 'dedication_sheet.dart';
import 'reminders_widget_sheet.dart';

/// القائمة الجانبية اليمين (RTL Drawer) لتطبيق «السكينة»:
/// تصميم زمردي داكن فخم يحمل الشعار والاسم والإهداء، مع 9 عناصر مرتبة للوصول السريع.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  void _closeAndRun(BuildContext context, VoidCallback action) {
    Navigator.pop(context);
    action();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final themeProvider = context.watch<ThemeProvider>();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor:
            isDark ? AppTheme.darkBackground : AppTheme.lightBackground,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
      child: Drawer(
        key: const Key('app_main_drawer'),
        backgroundColor: isDark ? const Color(0xFF070C0A) : colorScheme.surface,
        child: Column(
        children: [
          // Deep Emerald Luxurious Header
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              18,
              MediaQuery.paddingOf(context).top + 20,
              18,
              18,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: isDark
                    ? const [Color(0xFF0B2B1C), Color(0xFF06160E)]
                    : const [Color(0xFF0F5132), Color(0xFF0A3722)],
              ),
              border: Border(
                bottom: BorderSide(
                  color: const Color(0xFFD9B66B).withValues(alpha: 0.4),
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: const Color(0xFFD9B66B).withValues(alpha: 0.65),
                          width: 1.3,
                        ),
                      ),
                      child: const Icon(
                        Icons.auto_stories_rounded,
                        color: Color(0xFFD9B66B),
                        size: 27,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'السكينة',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'تلاوات قرآنية ومواقيت الصلاة',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFFD2E5DA),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9B66B).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFD9B66B).withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Text(
                    'صدقة جارية • مجاني بدون إعلانات',
                    style: TextStyle(
                      color: Color(0xFFF3DCA0),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 9 Ordered Navigation Items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              children: [
                _DrawerNavTile(
                  icon: Icons.mosque_rounded,
                  title: 'مواقيت الصلاة والأذان',
                  subtitle: 'حساب فلكي أوفلاين وتنبيهات الصلوات',
                  isActive: true,
                  onTap: () =>
                      _closeAndRun(context, () => PrayerTimesScreen.open(context)),
                ),
                _DrawerNavTile(
                  icon: Icons.menu_book_rounded,
                  title: 'المصحف الشريف',
                  subtitle: 'قراءة بالرسم العثماني وحفظ وتفسير',
                  onTap: () =>
                      _closeAndRun(context, () => MushafScreen.open(context)),
                ),
                _DrawerNavTile(
                  icon: Icons.groups_rounded,
                  title: 'الختمة الجماعية',
                  subtitle: 'شارك ختمة مع العائلة بدون تسجيل دخول',
                  onTap: () => _closeAndRun(
                    context,
                    () => GroupKhatmahListScreen.open(context),
                  ),
                ),
                _DrawerNavTile(
                  icon: Icons.headphones_rounded,
                  title: 'التلاوات والقراء',
                  subtitle: 'فهرس السور الـ 114 والصوتيات',
                  onTap: () => _closeAndRun(
                    context,
                    () => RecitationsScreen.open(context),
                  ),
                ),
                _DrawerNavTile(
                  icon: Icons.auto_awesome_rounded,
                  title: 'أذكار الصباح والمساء والمسبحة',
                  subtitle: 'حصن المسلم 100% أوفلاين',
                  onTap: () =>
                      _closeAndRun(context, () => AdhkarScreen.open(context)),
                ),
                _DrawerNavTile(
                  icon: Icons.explore_outlined,
                  title: 'اتجاه القبلة',
                  subtitle: 'حساب فلكي وبوصلة أوفلاين',
                  onTap: () =>
                      _closeAndRun(context, () => QiblaScreen.open(context)),
                ),
                _DrawerNavTile(
                  icon: Icons.download_for_offline_outlined,
                  title: 'التحميلات والمفضلة',
                  subtitle: 'إدارة السور المحمّلة للعمل أوفلاين',
                  onTap: () => _closeAndRun(
                    context,
                    () => DownloadsManagerScreen.open(context),
                  ),
                ),
                _DrawerNavTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'التذكيرات اللطيفة والويدجت',
                  subtitle: 'أوقات الأذكار والكهف وويدجت الشاشة',
                  onTap: () => _closeAndRun(
                    context,
                    () => RemindersWidgetSheet.show(context),
                  ),
                ),
                const Divider(height: 16),
                // Item 8: Theme Toggle
                ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  leading: Icon(
                    isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    color: colorScheme.primary,
                    size: 22,
                  ),
                  title: Text(
                    'المظهر (${isDark ? 'الوضع الليلي' : 'الوضع النهاري'})',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  trailing: Switch.adaptive(
                    value: isDark,
                    onChanged: (_) => themeProvider.toggleTheme(),
                  ),
                  onTap: themeProvider.toggleTheme,
                ),
                // Item 9: Dedication & About
                _DrawerNavTile(
                  icon: Icons.volunteer_activism_outlined,
                  title: 'الإهداء وحول التطبيق',
                  subtitle: 'عن روح الوالد أمين محمد عمر الفرا رحمه الله',
                  onTap: () => _closeAndRun(
                    context,
                    () => DedicationSheet.show(context),
                  ),
                ),
              ],
            ),
          ),

          // Bottom quick share button
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () =>
                    _closeAndRun(context, () => ShareService.shareApp(context)),
                icon: const Icon(Icons.share_rounded, size: 17),
                label: const Text('مشاركة التطبيق (صدقة جارية)'),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _DrawerNavTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isActive;
  final VoidCallback onTap;

  const _DrawerNavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.isActive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: isActive
            ? cs.primaryContainer.withValues(alpha: 0.75)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        child: ListTile(
          dense: true,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          leading: Icon(
            icon,
            size: 22,
            color: isActive ? cs.primary : cs.onSurface.withValues(alpha: 0.72),
          ),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: isActive ? FontWeight.w800 : FontWeight.w700,
              color: isActive ? cs.primary : cs.onSurface,
            ),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 11,
              color: cs.onSurface.withValues(alpha: 0.62),
            ),
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}
