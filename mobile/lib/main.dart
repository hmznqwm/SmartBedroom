import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ui/screens/sleep_monitor_screen.dart';
import 'ui/theme/app_colors.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.white,
      systemNavigationBarDividerColor: AppColors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const SmartSleepApp());
}

class SmartSleepApp extends StatelessWidget {
  const SmartSleepApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Sleep Monitor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppColors.slate50,
        colorScheme: const ColorScheme.light(
          primary: AppColors.navy,
          onPrimary: AppColors.white,
          secondary: AppColors.blue,
          onSecondary: AppColors.white,
          surface: AppColors.white,
          onSurface: AppColors.navy,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.navy,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            systemNavigationBarColor: AppColors.white,
            systemNavigationBarDividerColor: AppColors.white,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
        ),
        timePickerTheme: const TimePickerThemeData(
          backgroundColor: AppColors.white,
          hourMinuteColor: AppColors.blueSoft,
          hourMinuteTextColor: AppColors.navy,
          dialBackgroundColor: AppColors.slate50,
          dialHandColor: AppColors.blue,
          dialTextColor: AppColors.navy,
          entryModeIconColor: AppColors.navy,
        ),
        fontFamily: 'Roboto',
      ),
      home: const SleepMonitorScreen(),
    );
  }
}
