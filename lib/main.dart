import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'providers/audio_provider.dart';
import 'providers/download_provider.dart';
import 'providers/library_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/splash_screen.dart';
import 'services/audio_repository.dart';
import 'services/bulk_download_service.dart';
import 'services/quran_audio_handler.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storageService = await StorageService.init();
  final audioRepository = AudioRepository(storageService);
  final bulkDownloadService = BulkDownloadService(audioRepository);

  final audioHandler = await AudioService.init(
    builder: () => QuranAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.alsakeenah.al_sakeenah.audio',
      androidNotificationChannelName: 'تلاوات السكينة',
      androidNotificationChannelDescription:
          'أزرار التحكم في تشغيل التلاوات القرآنية في الخلفية وشاشة القفل',
      androidNotificationIcon: 'drawable/ic_stat_alsakeenah',
      notificationColor: Color(0xFF0F5132),
      androidShowNotificationBadge: false,
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
      androidNotificationClickStartsActivity: true,
    ),
  );

  runApp(
    AlSakeenahApp(
      storageService: storageService,
      audioRepository: audioRepository,
      bulkDownloadService: bulkDownloadService,
      audioHandler: audioHandler,
    ),
  );
}

class AlSakeenahApp extends StatelessWidget {
  final StorageService storageService;
  final AudioRepository audioRepository;
  final BulkDownloadService bulkDownloadService;
  final QuranAudioHandler audioHandler;

  const AlSakeenahApp({
    super.key,
    required this.storageService,
    required this.audioRepository,
    required this.bulkDownloadService,
    required this.audioHandler,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>(
          create: (_) => ThemeProvider(storageService),
        ),
        ChangeNotifierProvider<LibraryProvider>(
          create: (_) => LibraryProvider(storageService, audioRepository),
        ),
        ChangeNotifierProvider<DownloadProvider>(
          create: (ctx) => DownloadProvider(
            repository: audioRepository,
            bulkService: bulkDownloadService,
            library: ctx.read<LibraryProvider>(),
          ),
        ),
        ChangeNotifierProvider<AudioProvider>(
          create: (ctx) => AudioProvider(
            handler: audioHandler,
            repository: audioRepository,
            storage: storageService,
            library: ctx.read<LibraryProvider>(),
          ),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          final isDark = themeProvider.isDarkMode;
          final overlayStyle = isDark
              ? const SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: Brightness.light,
                  systemNavigationBarColor: AppTheme.darkBackground,
                  systemNavigationBarIconBrightness: Brightness.light,
                )
              : const SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: Brightness.dark,
                  systemNavigationBarColor: AppTheme.lightBackground,
                  systemNavigationBarIconBrightness: Brightness.dark,
                );

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayStyle,
            child: MaterialApp(
              title: 'السكينة - تلاوات قرآنية',
              debugShowCheckedModeBanner: false,
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: AppTheme.lightTheme(),
              darkTheme: AppTheme.darkTheme(),
              themeMode: themeProvider.themeMode,
              home: const SplashScreen(),
            ),
          );
        },
      ),
    );
  }
}
