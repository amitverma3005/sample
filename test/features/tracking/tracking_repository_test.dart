import 'dart:async';

import 'package:flutter_architecture_demo/features/tracking/data/datasources/location_datasource.dart';
import 'package:flutter_architecture_demo/features/tracking/data/datasources/websocket_datasource.dart';
import 'package:flutter_architecture_demo/features/tracking/data/repositories/tracking_repository_impl.dart';
import 'package:flutter_architecture_demo/features/tracking/domain/entities/tracking_entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockLocationDataSource extends Mock implements LocationDataSource {}

class _MockWebSocketDataSource extends Mock implements WebSocketDataSource {}

void main() {
  late _MockLocationDataSource locationDs;
  late _MockWebSocketDataSource socketDs;
  late StreamController<LocationPoint> gpsController;
  late StreamController<SocketConnectionStatus> statusController;
  late TrackingRepositoryImpl repository;

  setUp(() {
    locationDs = _MockLocationDataSource();
    socketDs = _MockWebSocketDataSource();
    gpsController = StreamController<LocationPoint>.broadcast();
    statusController = StreamController<SocketConnectionStatus>.broadcast();

    when(() => locationDs.previewRoute).thenReturn(const []);
    when(() => locationDs.startStream()).thenAnswer((_) => gpsController.stream);
    when(() => locationDs.stopStream()).thenAnswer((_) async {});
    when(() => socketDs.statusStream).thenAnswer((_) => statusController.stream);
    when(() => socketDs.eventStream).thenAnswer((_) => const Stream.empty());
    when(() => socketDs.dispose()).thenAnswer((_) async {});

    repository = TrackingRepositoryImpl(
      locationDataSource: locationDs,
      webSocketDataSource: socketDs,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await gpsController.close();
    await statusController.close();
  });

  test('buffers GPS points while backgrounded and flushes batch on resume', () async {
    final bufferedCounts = <int>[];
    final sub = repository.bufferedCountStream.listen(bufferedCounts.add);
    repository.connectionStatusStream.listen((_) {});
    statusController.add(SocketConnectionStatus.connected);
    await Future<void>.delayed(Duration.zero);

    await repository.startGpsTracking();
    repository.setAppBackgrounded(true);

    gpsController.add(
      LocationPoint(
        latitude: 37.79,
        longitude: -122.39,
        speedMps: 10,
        headingDeg: 90,
        accuracyMeters: 4,
        timestamp: DateTime.utc(2026, 1, 1),
        sequence: 1,
      ),
    );
    gpsController.add(
      LocationPoint(
        latitude: 37.78,
        longitude: -122.38,
        speedMps: 11,
        headingDeg: 95,
        accuracyMeters: 4,
        timestamp: DateTime.utc(2026, 1, 1, 0, 0, 2),
        sequence: 2,
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(bufferedCounts, [1, 2]);
    verifyNever(() => socketDs.sendJson(any()));

    repository.setAppBackgrounded(false);
    await Future<void>.delayed(Duration.zero);

    final captured =
        verify(() => socketDs.sendJson(captureAny())).captured.single
            as Map<String, dynamic>;
    expect(captured['type'], 'location.batch');
    expect((captured['points'] as List<dynamic>).length, 2);
    expect(bufferedCounts.last, 0);

    await sub.cancel();
  });
}
