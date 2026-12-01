import '../entities/tracking_entities.dart';

abstract interface class TrackingRepository {
  Stream<SocketConnectionStatus> get connectionStatusStream;
  Stream<SocketEvent> get socketEventsStream;
  Stream<LocationPoint> get locationStream;
  Stream<int> get bufferedCountStream;

  List<LocationPoint> get routePreviewPoints;

  Future<void> connectSocket();
  Future<void> disconnectSocket();
  Future<void> simulateUnexpectedSocketDrop();
  void sendPing();
  void sendDispatchMessage(String text);

  Future<void> startGpsTracking();
  Future<void> stopGpsTracking();
  void setAppBackgrounded(bool isBackgrounded);
  Future<void> dispose();
}
