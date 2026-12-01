import 'demo_backend.dart';

DemoBackend createPlatformDemoBackend() => _StubDemoBackend();

/// Fallback stub for Web builds where `dart:io` `HttpServer` is unavailable.
class _StubDemoBackend implements DemoBackend {
  bool _running = false;

  @override
  bool get isRunning => _running;

  @override
  String get restBaseUrl => 'https://demo.local.invalid/api/v1';

  @override
  String get webSocketUrl => 'wss://demo.local.invalid/ws/tracking';

  @override
  Future<void> start() async {
    _running = true;
  }

  @override
  Future<void> stop() async {
    _running = false;
  }
}
