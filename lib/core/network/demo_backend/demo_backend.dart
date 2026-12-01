import 'demo_backend_stub.dart'
    if (dart.library.io) 'demo_backend_io.dart';

/// Abstraction for the zero-key local simulator backend.
///
/// On IO platforms (iOS, Android, macOS, Windows, Linux), this binds an actual
/// `dart:io` `HttpServer` + `WebSocketTransformer` on `127.0.0.1:<ephemeralPort>`
/// so `Dio` and `WebSocketChannel` execute real TCP/HTTP/WS round-trips without
/// any external server or API keys.
abstract class DemoBackend {
  String get restBaseUrl;
  String get webSocketUrl;
  bool get isRunning;

  Future<void> start();
  Future<void> stop();

  static DemoBackend create() => createPlatformDemoBackend();
}
