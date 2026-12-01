import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/config/app_config.dart';
import 'core/network/demo_backend/demo_backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Optional: Pass real production/sandbox keys here, or leave unset to run
  // completely free in Zero-Key Simulator Mode out of the box.
  //
  // AppConfig.configure(
  //   restBaseUrl: 'https://api.yourdomain.com/v1',
  //   apiKey: 'Bearer ...',
  //   socketUrl: 'wss://ws.yourdomain.com/tracking',
  //   stripePublishableKey: 'pk_test_...',
  //   stripeBackendEndpoint: 'https://api.yourdomain.com/v1/payments/intents',
  //   appleMerchantId: 'merchant.com.yourdomain.app',
  //   useDemoMode: false,
  //   useSimulatedGps: false,
  // );
  AppConfig.resetToDemoMode();

  final demoBackend = DemoBackend.create();
  await demoBackend.start();

  runApp(ArchitectureDemoApp(demoBackend: demoBackend));
}
