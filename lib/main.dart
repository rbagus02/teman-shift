import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_screen.dart';
import 'services/schedule_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final storage = await ScheduleStorage.create();
  runApp(TemanShiftApp(storage: storage));
}

class TemanShiftApp extends StatelessWidget {
  const TemanShiftApp({
    super.key,
    required this.storage,
  });

  final ScheduleStorage storage;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Teman Shift',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
      ),
      home: HomeScreen(storage: storage),
    );
  }
}
