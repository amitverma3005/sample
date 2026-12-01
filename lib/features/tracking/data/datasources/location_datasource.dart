import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../app/config/app_config.dart';
import '../../domain/entities/tracking_entities.dart';

abstract interface class LocationDataSource {
  List<LocationPoint> get previewRoute;
  Stream<LocationPoint> startStream();
  Future<void> stopStream();
}

/// Switches automatically between [SimulatedGpsRouteDataSource] (zero-setup
/// simulator route) and [DeviceGeolocatorDataSource] (real hardware/GPX GPS)
/// based on [AppConfig.useSimulatedGps].
class AdaptiveLocationDataSource implements LocationDataSource {
  AdaptiveLocationDataSource({required this._config})
    : _simulated = SimulatedGpsRouteDataSource(),
      _device = DeviceGeolocatorDataSource();

  final AppConfig _config;
  final SimulatedGpsRouteDataSource _simulated;
  final DeviceGeolocatorDataSource _device;
  LocationDataSource? _active;

  @override
  List<LocationPoint> get previewRoute => _simulated.previewRoute;

  @override
  Stream<LocationPoint> startStream() {
    _active = _config.useSimulatedGps ? _simulated : _device;
    return _active!.startStream();
  }

  @override
  Future<void> stopStream() async {
    await _active?.stopStream();
    _active = null;
  }
}

/// Interpolated San Francisco Embarcadero -> Mission Bay delivery loop.
class SimulatedGpsRouteDataSource implements LocationDataSource {
  static const List<(double lat, double lng)> _waypoints = [
    (37.7955, -122.3937), // Ferry Building
    (37.7902, -122.3894), // Pier 14
    (37.7848, -122.3881), // Rincon Park
    (37.7785, -122.3879), // Oracle Park / 2nd St
    (37.7720, -122.3910), // Mission Creek
    (37.7681, -122.3917), // Mission Bay Lab
    (37.7715, -122.3965), // 7th St Loop
    (37.7798, -122.3982), // Townsend
    (37.7880, -122.3970), // Howard St
    (37.7955, -122.3937), // Back to Ferry Building
  ];

  Timer? _timer;
  StreamController<LocationPoint>? _controller;
  int _segmentIndex = 0;
  double _segmentProgress = 0.0;
  int _sequence = 0;

  @override
  List<LocationPoint> get previewRoute => [
    for (var i = 0; i < _waypoints.length; i++)
      LocationPoint(
        latitude: _waypoints[i].$1,
        longitude: _waypoints[i].$2,
        speedMps: 11.2,
        headingDeg: 0,
        accuracyMeters: 4.5,
        timestamp: DateTime.now().toUtc(),
        sequence: i,
      ),
  ];

  @override
  Stream<LocationPoint> startStream() {
    _timer?.cancel();
    _controller?.close();
    _controller = StreamController<LocationPoint>.broadcast();

    // Emit initial point immediately.
    _emitStep();
    _timer = Timer.periodic(
      const Duration(milliseconds: 1100),
      (_) => _emitStep(),
    );
    return _controller!.stream;
  }

  void _emitStep() {
    final controller = _controller;
    if (controller == null || controller.isClosed) return;

    final start = _waypoints[_segmentIndex];
    final nextIndex = (_segmentIndex + 1) % _waypoints.length;
    final end = _waypoints[nextIndex];

    final lat = start.$1 + (end.$1 - start.$1) * _segmentProgress;
    final lng = start.$2 + (end.$2 - start.$2) * _segmentProgress;
    final heading = _bearingDegrees(start.$1, start.$2, end.$1, end.$2);
    final speedMps = 9.5 + (math.sin(_sequence * 0.6) * 2.5);

    _sequence++;
    controller.add(
      LocationPoint(
        latitude: lat,
        longitude: lng,
        speedMps: speedMps,
        headingDeg: heading,
        accuracyMeters: 3.8 + ((_sequence % 3) * 0.7),
        timestamp: DateTime.now().toUtc(),
        sequence: _sequence,
      ),
    );

    _segmentProgress += 0.34;
    if (_segmentProgress >= 1.0) {
      _segmentProgress = 0.0;
      _segmentIndex = nextIndex;
    }
  }

  double _bearingDegrees(double lat1, double lon1, double lat2, double lon2) {
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final y = math.sin(dLon) * math.cos(lat2 * math.pi / 180.0);
    final x =
        math.cos(lat1 * math.pi / 180.0) * math.sin(lat2 * math.pi / 180.0) -
        math.sin(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.cos(dLon);
    final bearing = math.atan2(y, x) * 180.0 / math.pi;
    return (bearing + 360.0) % 360.0;
  }

  @override
  Future<void> stopStream() async {
    _timer?.cancel();
    _timer = null;
    await _controller?.close();
    _controller = null;
  }
}

/// Real device/simulator GPS implementation using `package:geolocator`.
///
/// Configured with platform-specific background settings:
/// - Android: `AndroidSettings` with persistent Foreground Notification.
/// - Apple (iOS/macOS): `AppleSettings` with `allowBackgroundLocationUpdates`.
class DeviceGeolocatorDataSource implements LocationDataSource {
  StreamSubscription<Position>? _sub;
  StreamController<LocationPoint>? _controller;
  int _sequence = 0;

  @override
  List<LocationPoint> get previewRoute => const [];

  @override
  Stream<LocationPoint> startStream() {
    _sub?.cancel();
    _controller?.close();
    _controller = StreamController<LocationPoint>.broadcast();
    _initAndListen();
    return _controller!.stream;
  }

  Future<void> _initAndListen() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _controller?.addError(
          Exception('Device location services are disabled.'),
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _controller?.addError(
          Exception('Location permission denied ($permission).'),
        );
        return;
      }

      late final LocationSettings settings;
      if (defaultTargetPlatform == TargetPlatform.android) {
        settings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
          intervalDuration: const Duration(seconds: 2),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Live Dispatch Tracking',
            notificationText: 'Streaming GPS telemetry in background',
            enableWakeLock: true,
          ),
        );
      } else if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        settings = AppleSettings(
          accuracy: LocationAccuracy.high,
          activityType: ActivityType.automotiveNavigation,
          distanceFilter: 5,
          pauseLocationUpdatesAutomatically: false,
          allowBackgroundLocationUpdates: true,
          showBackgroundLocationIndicator: true,
        );
      } else {
        settings = const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
        );
      }

      _sub = Geolocator.getPositionStream(locationSettings: settings).listen(
        (pos) {
          _sequence++;
          _controller?.add(
            LocationPoint(
              latitude: pos.latitude,
              longitude: pos.longitude,
              speedMps: pos.speed < 0 ? 0 : pos.speed,
              headingDeg: pos.heading < 0 ? 0 : pos.heading,
              accuracyMeters: pos.accuracy,
              timestamp: pos.timestamp,
              sequence: _sequence,
            ),
          );
        },
        onError: (Object err) {
          _controller?.addError(err);
        },
      );
    } catch (err) {
      _controller?.addError(err);
    }
  }

  @override
  Future<void> stopStream() async {
    await _sub?.cancel();
    _sub = null;
    await _controller?.close();
    _controller = null;
  }
}
