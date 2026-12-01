part of 'tracking_bloc.dart';

class TrackingState extends Equatable {
  const TrackingState({
    this.connectionStatus = SocketConnectionStatus.disconnected,
    this.isGpsActive = false,
    this.isBackgrounded = false,
    this.bufferedCount = 0,
    this.routePreview = const [],
    this.breadcrumbs = const [],
    this.currentLocation,
    this.socketLogs = const [],
    this.gpsError,
  });

  final SocketConnectionStatus connectionStatus;
  final bool isGpsActive;
  final bool isBackgrounded;
  final int bufferedCount;
  final List<LocationPoint> routePreview;
  final List<LocationPoint> breadcrumbs;
  final LocationPoint? currentLocation;
  final List<SocketEvent> socketLogs;
  final String? gpsError;

  TrackingState copyWith({
    SocketConnectionStatus? connectionStatus,
    bool? isGpsActive,
    bool? isBackgrounded,
    int? bufferedCount,
    List<LocationPoint>? routePreview,
    List<LocationPoint>? breadcrumbs,
    LocationPoint? currentLocation,
    List<SocketEvent>? socketLogs,
    String? gpsError,
    bool clearGpsError = false,
  }) {
    return TrackingState(
      connectionStatus: connectionStatus ?? this.connectionStatus,
      isGpsActive: isGpsActive ?? this.isGpsActive,
      isBackgrounded: isBackgrounded ?? this.isBackgrounded,
      bufferedCount: bufferedCount ?? this.bufferedCount,
      routePreview: routePreview ?? this.routePreview,
      breadcrumbs: breadcrumbs ?? this.breadcrumbs,
      currentLocation: currentLocation ?? this.currentLocation,
      socketLogs: socketLogs ?? this.socketLogs,
      gpsError: clearGpsError ? null : (gpsError ?? this.gpsError),
    );
  }

  @override
  List<Object?> get props => [
    connectionStatus,
    isGpsActive,
    isBackgrounded,
    bufferedCount,
    routePreview,
    breadcrumbs,
    currentLocation,
    socketLogs,
    gpsError,
  ];
}
