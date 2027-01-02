import 'package:flutter/material.dart';
import '../services/kids_storage_service.dart';
import '../theme/kids_theme.dart';
import 'kids_certificates_screen.dart';
import 'kids_garden_screen.dart';

/// شاشة موحّدة «حديقتي وشهاداتي» بتبويبين واضحين:
/// - التبويب الأول: حديقة الحسنات الحيّة.
/// - التبويب الثاني: نجومي وأوسمتي وشهادة الفخر القابلة للمشاركة.
class KidsGardenAndCertsScreen extends StatelessWidget {
  final KidsController controller;
  final int initialTabIndex;

  const KidsGardenAndCertsScreen({
    super.key,
    required this.controller,
    this.initialTabIndex = 0,
  });

  static Future<void> open(
    BuildContext context,
    KidsController controller, {
    int initialTabIndex = 0,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsGardenAndCertsScreen(
          controller: controller,
          initialTabIndex: initialTabIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final isNight = controller.parental.isNightTheme;
        final profile = controller.activeProfile;

        return DefaultTabController(
          length: 2,
          initialIndex: initialTabIndex.clamp(0, 1),
          child: Scaffold(
            body: KidsSkyBackground(
              isNight: isNight,
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                      child: Row(
                        children: [
                          IconButton.filledTonal(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'حديقتي وشهاداتي',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: KidsTheme.textPrimary(isNight),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              '${profile.stars} ⭐',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                      decoration: BoxDecoration(
                        color: KidsTheme.cardSurface(isNight),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: TabBar(
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: const Color(0xFF16A34A),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: KidsTheme.textPrimary(isNight),
                        labelStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                        tabs: const [
                          Tab(text: 'حديقة الحسنات'),
                          Tab(text: 'نجومي وشهاداتي'),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          KidsGardenScreen(
                            controller: controller,
                            embedded: true,
                          ),
                          KidsCertificatesScreen(
                            controller: controller,
                            embedded: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
