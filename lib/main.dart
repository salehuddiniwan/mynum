import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/home_shell.dart';
import 'state/app_state.dart';
import 'theme/brand.dart';
import 'widgets/adaptive_frame.dart';
import 'widgets/pointer_tracker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // LOAD: read the saved data from the phone before showing anything.
  final prefs = await SharedPreferences.getInstance();
  runApp(MynumApp(state: AppState(prefs)));
}

class MynumApp extends StatelessWidget {
  const MynumApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    // AppScope shares the state with every screen below it.
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'MYNUM',
        debugShowCheckedModeBanner: false,
        theme: Brand.theme(),
        builder: (context, child) =>
            PointerTracker(child: AdaptiveFrame(child: child!)),
        home: const HomeShell(),
      ),
    );
  }
}
