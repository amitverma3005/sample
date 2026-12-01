import 'package:flutter/foundation.dart';

/// Environment and credential configuration for the application.
///
/// By default, the app boots in **Zero-Key Simulator Mode** ([useDemoMode] = true)
/// so reviewers can test REST APIs, BLoC error states, WebSockets, background
/// GPS tracking, and Stripe/Apple Pay state transitions immediately without
/// provisioning external accounts or API keys.
///
/// To connect live production or sandbox backends, invoke [configure] at
/// startup (or via the in-app Credentials & Mode sheet):
/// ```dart
/// AppConfig.configure(
///   restBaseUrl: 'https://api.example.com/v1',
///   apiKey: 'Bearer sk_live_...',
///   socketUrl: 'wss://ws.example.com/tracking',
///   stripePublishableKey: 'pk_test_...',
///   appleMerchantId: 'merchant.com.example.app',
///   useDemoMode: false,
/// );
/// ```
class AppConfig extends ChangeNotifier {
  AppConfig._({
    required this.restBaseUrl,
    required this.apiKey,
    required this.socketUrl,
    required this.stripePublishableKey,
    required this.stripeBackendEndpoint,
    required this.appleMerchantId,
    required this.useDemoMode,
    required this.useSimulatedGps,
  });

  static final AppConfig instance = AppConfig._(
    restBaseUrl: '',
    apiKey: '',
    socketUrl: '',
    stripePublishableKey: '',
    stripeBackendEndpoint: '',
    appleMerchantId: 'merchant.com.amit.demo',
    useDemoMode: true,
    useSimulatedGps: true,
  );

  String restBaseUrl;
  String apiKey;
  String socketUrl;
  String stripePublishableKey;
  String stripeBackendEndpoint;
  String appleMerchantId;
  bool useDemoMode;
  bool useSimulatedGps;

  /// Configures API endpoints and third-party keys in one place.
  ///
  /// When [useDemoMode] is `null`, it automatically disables demo mode if both
  /// [restBaseUrl] and [socketUrl] are non-empty; otherwise it keeps demo mode
  /// enabled so the app always runs cleanly out of the box.
  static void configure({
    String? restBaseUrl,
    String? apiKey,
    String? socketUrl,
    String? stripePublishableKey,
    String? stripeBackendEndpoint,
    String? appleMerchantId,
    bool? useDemoMode,
    bool? useSimulatedGps,
  }) {
    final nextRest = restBaseUrl ?? instance.restBaseUrl;
    final nextSocket = socketUrl ?? instance.socketUrl;
    final autoDemo =
        useDemoMode ?? (nextRest.trim().isEmpty || nextSocket.trim().isEmpty);

    instance
      ..restBaseUrl = nextRest.trim()
      ..apiKey = (apiKey ?? instance.apiKey).trim()
      ..socketUrl = nextSocket.trim()
      ..stripePublishableKey =
          (stripePublishableKey ?? instance.stripePublishableKey).trim()
      ..stripeBackendEndpoint =
          (stripeBackendEndpoint ?? instance.stripeBackendEndpoint).trim()
      ..appleMerchantId =
          (appleMerchantId ?? instance.appleMerchantId).trim()
      ..useDemoMode = autoDemo
      ..useSimulatedGps = useSimulatedGps ?? instance.useSimulatedGps
      ..notifyListeners();
  }

  /// Resets all overrides back to Zero-Key Simulator Demo Mode.
  static void resetToDemoMode() {
    configure(
      restBaseUrl: '',
      apiKey: '',
      socketUrl: '',
      stripePublishableKey: '',
      stripeBackendEndpoint: '',
      appleMerchantId: 'merchant.com.amit.demo',
      useDemoMode: true,
      useSimulatedGps: true,
    );
  }

  /// Whether live Stripe keys have been provided.
  bool get hasLiveStripeConfig =>
      !useDemoMode &&
      stripePublishableKey.isNotEmpty &&
      stripeBackendEndpoint.isNotEmpty;
}
