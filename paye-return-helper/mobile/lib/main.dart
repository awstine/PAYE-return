import 'package:flutter/material.dart';

import 'screens/returns_list_screen.dart';
import 'services/api_service.dart';

void main() {
  runApp(PayeReturnHelperApp(apiService: ApiService()));
}

class PayeReturnHelperApp extends StatelessWidget {
  final ApiService apiService;

  const PayeReturnHelperApp({
    super.key,
    required this.apiService,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PAYE Return Helper',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0D6E6E)),
        useMaterial3: true,
      ),
      home: ReturnsListScreen(apiService: apiService),
    );
  }
}
