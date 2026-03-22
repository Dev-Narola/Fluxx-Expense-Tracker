import 'package:flutter/material.dart';
import 'package:get/get.dart';

void main() {
  runApp(const FluxApp());
}

class FluxApp extends StatelessWidget {
  const FluxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Flux',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(), // Placeholder — replaced in Step 2
      home: const Scaffold(
        body: Center(
          child: Text(
            'Flux — Personal Finance OS',
            style: TextStyle(fontSize: 24),
          ),
        ),
      ),
    );
  }
}
