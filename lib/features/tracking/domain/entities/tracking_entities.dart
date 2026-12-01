import 'package:equatable/equatable.dart';

enum SocketConnectionStatus {
  disconnected('Disconnected'),
  connecting('Connecting...'),
  connected('Connected'),
  reconnecting('Reconnecting...'),
  error('Error');

  const SocketConnectionStatus(this.label);
  final String label;
}

class LocationPoint extends Equatable {
  const LocationPoint({
    required this.latitude,
    required this.longitude,
    required this.speedMps,
    required this.headingDeg,
    required this.accuracyMeters,
    required this.timestamp,
    required this.sequence,
    this.isBackgroundBuffered = false,
  });

  final double latitude;
  final double longitude;
  final double speedMps;
  final double headingDeg;
  final double accuracyMeters;
  final DateTime timestamp;
  final int sequence;
  final bool isBackgroundBuffered;

  double get speedKmh => speedMps * 3.6;

  Map<String, dynamic> toJson() => {
    'seq': sequence,
    'lat': double.parse(latitude.toStringAsFixed(6)),
    'lng': double.parse(longitude.toStringAsFixed(6)),
    'speedMps': double.parse(speedMps.toStringAsFixed(2)),
    'headingDeg': double.parse(headingDeg.toStringAsFixed(1)),
    'accuracyM': double.parse(accuracyMeters.toStringAsFixed(1)),
    'buffered': isBackgroundBuffered,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };

  @override
  List<Object?> get props => [
    latitude,
    longitude,
    speedMps,
    headingDeg,
    accuracyMeters,
    timestamp,
    sequence,
    isBackgroundBuffered,
  ];
}

enum SocketEventDirection { outgoing, incoming, system }

class SocketEvent extends Equatable {
  const SocketEvent({
    required this.direction,
    required this.type,
    required this.summary,
    required this.timestamp,
  });

  final SocketEventDirection direction;
  final String type;
  final String summary;
  final DateTime timestamp;

  @override
  List<Object?> get props => [direction, type, summary, timestamp];
}
