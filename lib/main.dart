import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'app/core/theme/app_theme.dart';
import 'app/modules/home/home_binding.dart';
import 'app/modules/home/home_view.dart';

void main() {
  runApp(const WifiTransferApp());
}

class WifiTransferApp extends StatelessWidget {
  const WifiTransferApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Wifi Transfer',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.light,
      initialBinding: HomeBinding(),
      home: const HomeView(),
    );
  }
}
