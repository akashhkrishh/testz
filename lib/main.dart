import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:swtch_app_curosr/providers/settings_provider.dart';
import 'package:swtch_app_curosr/screens/home_screen.dart';
import 'package:swtch_app_curosr/services/background_music_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Allow the app to rotate only to practical orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  final settingsProvider = SettingsProvider();
  await settingsProvider.init();

  runApp(
    ChangeNotifierProvider(
      create: (context) => settingsProvider,
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final BackgroundMusicService _musicService = BackgroundMusicService();
  late final SettingsProvider _settingsProvider;

  @override
  void initState() {
    super.initState();
    _settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        // Pause music when app goes to background
        _musicService.pauseBackgroundMusic();
        break;
      case AppLifecycleState.resumed:
        // Resume music when app comes back to foreground
        if (_settingsProvider.isMusicEnabled) {
          _musicService.resumeBackgroundMusic();
        }
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settings, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Edubee',
          theme: ThemeData(
            brightness: Brightness.light,
            primarySwatch: Colors.blue,
            visualDensity: VisualDensity.adaptivePlatformDensity,
            textTheme: Theme.of(context).textTheme.apply(
                  fontSizeFactor: settings.fontScale,
                ),
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            primarySwatch: Colors.blue,
            visualDensity: VisualDensity.adaptivePlatformDensity,
            textTheme: Theme.of(context).textTheme.apply(
                  fontSizeFactor: settings.fontScale,
                  bodyColor: Colors.white,
                  displayColor: Colors.white,
                ),
          ),
          themeMode: settings.themeMode,
          home: const HomeScreen(),
        );
      },
    );
  }
}
