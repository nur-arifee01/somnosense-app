import 'package:flutter/material.dart';
import 'package:mdsflutter_example/AppModel.dart';
import 'package:mdsflutter_example/sleep_session_model.dart';
import 'package:mdsflutter_example/somnosense_shell.dart';
import 'package:mdsflutter_example/somnosense_theme.dart';
import 'package:provider/provider.dart';

void main() {
  final appModel = AppModel();
  final sleepSession = SleepSessionModel();
  appModel.attachSleepSession(sleepSession);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppModel>.value(value: appModel),
        ChangeNotifierProvider<SleepSessionModel>.value(value: sleepSession),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SomnoSense AI',
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: SomnoColors.bgLight,
          colorScheme: ColorScheme.fromSeed(
            seedColor: SomnoColors.indigo,
            primary: SomnoColors.indigo,
            secondary: SomnoColors.sky,
            surface: Colors.white,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: SomnoColors.textPrimary,
            foregroundColor: Colors.white,
            elevation: 0,
            centerTitle: false,
          ),
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: SomnoColors.borderLight, width: 1.0),
            ),
          ),
        ),
        home: const SomnoSenseShell(),
      ),
    ),
  );
}
