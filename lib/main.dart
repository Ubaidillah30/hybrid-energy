import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'services/mqtt_service.dart';
import 'theme/app_theme.dart';
import 'widgets/common_widgets.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_jadwal_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Di Android, plugin google-services kadang sudah otomatis membuat
  // FirebaseApp "[DEFAULT]" duluan (dari google-services.json) sebelum kode
  // Dart ini jalan -- dan `Firebase.apps` di sisi Dart belum tentu langsung
  // mendeteksinya. Jadi solusi paling aman adalah menangkap error
  // "duplicate-app" itu sendiri dan mengabaikannya (karena artinya Firebase
  // memang sudah siap dipakai).
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on FirebaseException catch (e) {
    if (e.code != 'duplicate-app') rethrow;
  }

  // Sambungkan ke broker MQTT (broker.emqx.io) untuk data monitoring & kontrol.
  // Tidak perlu ditunggu (await) supaya UI tidak nge-block; status koneksi
  // dipantau lewat MqttService.instance.connectionStream.
  unawaited(MqttService.instance.connect());

  runApp(const PompaDashboardApp());
}

class PompaDashboardApp extends StatefulWidget {
  const PompaDashboardApp({super.key});

  @override
  State<PompaDashboardApp> createState() => _PompaDashboardAppState();
}

class _PompaDashboardAppState extends State<PompaDashboardApp> {
  ThemeMode _themeMode = ThemeMode.dark;

  void _toggleTheme(bool isDark) {
    setState(() => _themeMode = isDark ? ThemeMode.dark : ThemeMode.light);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hybrid Energy',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      home: RootNavigation(
        isDarkMode: _themeMode == ThemeMode.dark,
        onThemeChanged: _toggleTheme,
      ),
    );
  }
}

class RootNavigation extends StatefulWidget {
  final bool isDarkMode;
  final ValueChanged<bool> onThemeChanged;

  const RootNavigation({
    super.key,
    required this.isDarkMode,
    required this.onThemeChanged,
  });

  @override
  State<RootNavigation> createState() => _RootNavigationState();
}

class _RootNavigationState extends State<RootNavigation> {
  int _currentIndex = 0;
  bool _isOnline = false;
  StreamSubscription<bool>? _connectionSub;

  final List<Widget> _pages = const [
    DashboardScreen(),
    HistoryJadwalScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _isOnline = MqttService.instance.isConnected;
    _connectionSub = MqttService.instance.connectionStream.listen((online) {
      if (mounted) setState(() => _isOnline = online);
    });
  }

  @override
  void dispose() {
    _connectionSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            GlobalTopBar(
              title: 'HYBRID ENERGY',
              isOnline: _isOnline,
              isDarkMode: widget.isDarkMode,
              onThemeChanged: widget.onThemeChanged,
            ),
            Expanded(
              child: IndexedStack(
                index: _currentIndex,
                children: _pages,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        backgroundColor: c.surface,
        selectedItemColor: c.accent,
        unselectedItemColor: c.textSecondary,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.access_time),
            label: 'History & Jadwal',
          ),
        ],
      ),
    );
  }
}