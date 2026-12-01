import 'dart:async';

import '../../domain/entities/tracking_entities.dart';
import '../../domain/repositories/tracking_repository.dart';
import '../datasources/location_datasource.dart';
import '../datasources/websocket_datasource.dart';

class TrackingRepositoryImpl implements TrackingRepository {
  TrackingRepositoryImpl({
    required this._locationDataSource,
    required this._webSocketDataSource,
  });

  final LocationDataSource _locationDataSource;
  final WebSocketDataSource _webSocketDataSource;

  final _locationOutController = StreamController<LocationPoint>.broadcast();
  final _bufferedCountController = StreamController<int>.broadcast();
  final List<LocationPoint> _backgroundBuffer = [];

  StreamSubscription<LocationPoint>? _gpsSub;
  bool _isBackgrounded = false;
  SocketConnectionStatus _lastSocketStatus =
      SocketConnectionStatus.disconnected;
  StreamSubscription<SocketConnectionStatus>? _statusSub;

  @override
  Stream<SocketConnectionStatus> get connectionStatusStream {
    _statusSub ??= _webSocketDataSource.statusStream.listen((status) {
      _lastSocketStatus = status;
      if (status == SocketConnectionStatus.connected &&
          !_isBackgrounded &&
          _backgroundBuffer.isNotEmpty) {
        _flushBuffer();
      }
    });
    return _webSocketDataSource.statusStream;
  }

  @override
  Stream<SocketEvent> get socketEventsStream =>
      _webSocketDataSource.eventStream;

  @override
  Stream<LocationPoint> get locationStream => _locationOutController.stream;

  @override
  Stream<int> get bufferedCountStream => _bufferedCountController.stream;

  @override
  List<LocationPoint> get routePreviewPoints =>
      _locationDataSource.previewRoute;

  @override
  Future<void> connectSocket() => _webSocketDataSource.connect();

  @override
  Future<void> disconnectSocket() => _webSocketDataSource.disconnect();

  @override
  Future<void> simulateUnexpectedSocketDrop() =>
      _webSocketDataSource.simulateUnexpectedDrop();

  @override
  void sendPing() {
    _webSocketDataSource.sendJson({
      'type': 'ping',
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  void sendDispatchMessage(String text) {
    _webSocketDataSource.sendJson({
      'type': 'dispatch.note',
      'message': text,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> startGpsTracking() async {
    await _gpsSub?.cancel();
    _gpsSub = _locationDataSource.startStream().listen(
      (rawPoint) {
        final point = LocationPoint(
          latitude: rawPoint.latitude,
          longitude: rawPoint.longitude,
          speedMps: rawPoint.speedMps,
          headingDeg: rawPoint.headingDeg,
          accuracyMeters: rawPoint.accuracyMeters,
          timestamp: rawPoint.timestamp,
          sequence: rawPoint.sequence,
          isBackgroundBuffered: _isBackgrounded,
        );

        _locationOutController.add(point);

        if (_isBackgrounded ||
            _lastSocketStatus != SocketConnectionStatus.connected) {
          _backgroundBuffer.add(point);
          _bufferedCountController.add(_backgroundBuffer.length);
        } else {
          _webSocketDataSource.sendJson({
            'type': 'location.update',
            'payload': point.toJson(),
          });
        }
      },
      onError: (Object err) {
        _locationOutController.addError(err);
      },
    );
  }

  @override
  Future<void> stopGpsTracking() async {
    await _gpsSub?.cancel();
    _gpsSub = null;
    await _locationDataSource.stopStream();
  }

  @override
  void setAppBackgrounded(bool isBackgrounded) {
    _isBackgrounded = isBackgrounded;
    if (!isBackgrounded &&
        _backgroundBuffer.isNotEmpty &&
        _lastSocketStatus == SocketConnectionStatus.connected) {
      _flushBuffer();
    }
  }

  void _flushBuffer() {
    if (_backgroundBuffer.isEmpty) return;
    final batch = List<LocationPoint>.from(_backgroundBuffer);
    _backgroundBuffer.clear();
    _bufferedCountController.add(0);
    _webSocketDataSource.sendJson({
      'type': 'location.batch',
      'points': batch.map((e) => e.toJson()).toList(),
    });
  }

  @override
  Future<void> dispose() async {
    await _gpsSub?.cancel();
    await _statusSub?.cancel();
    await _locationDataSource.stopStream();
    await _webSocketDataSource.dispose();
    await _locationOutController.close();
    await _bufferedCountController.close();
  }
}
