import 'package:flutter/material.dart';

import 'core/l10n.dart';
import 'core/settings/keep_screen_on.dart';
import 'core/theme/app_theme.dart';
import 'features/bluetooth/ble_service.dart';
import 'features/calibration/calibration_screen.dart';
import 'features/measurement/measurement_screen.dart';
import 'features/training/history_screen.dart';
import 'features/training/interval_session.dart';
import 'features/training/training_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await L10n.load();
  await CruxBleController.instance.loadCalibration();
  await TrainingRepository.instance.load();
  await KeepScreenOn.load();
  await IntervalSession.instance.load();
  runApp(const CruxApp());
}

class CruxApp extends StatelessWidget {
  const CruxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CRUX',
      scaffoldMessengerKey: messengerKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const CruxHomePage(),
    );
  }
}

class CruxHomePage extends StatefulWidget {
  const CruxHomePage({super.key});

  @override
  State<CruxHomePage> createState() => _CruxHomePageState();
}

class _CruxHomePageState extends State<CruxHomePage> {
  int _selectedIndex = 0;

  final List<Widget> _pages = const [
    MeasurementScreen(),
    HistoryScreen(),
    CalibrationScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 언어를 바꾸면 현재 화면을 새로 만든다.
      body: ValueListenableBuilder(
        valueListenable: L10n.language,
        builder: (context, language, _) => KeyedSubtree(
          key: ValueKey((language, _selectedIndex)),
          child: _pages[_selectedIndex],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.show_chart), label: 'Measure'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Calibrate'),
        ],
      ),
    );
  }
}
