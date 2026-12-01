part of 'tracking_bloc.dart';

sealed class TrackingEvent extends Equatable {
  const TrackingEvent();

  @override
  List<Object?> get props => [];
}

final class TrackingInitialized extends TrackingEvent {
  const TrackingInitialized();
}

final class TrackingSocketConnectRequested extends TrackingEvent {
  const TrackingSocketConnectRequested();
}

final class TrackingSocketDisconnectRequested extends TrackingEvent {
  const TrackingSocketDisconnectRequested();
}

final class TrackingSocketDropSimulated extends TrackingEvent {
  const TrackingSocketDropSimulated();
}

final class TrackingPingRequested extends TrackingEvent {
  const TrackingPingRequested();
}

final class TrackingMessageSent extends TrackingEvent {
  const TrackingMessageSent(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}

final class TrackingGpsStarted extends TrackingEvent {
  const TrackingGpsStarted();
}

final class TrackingGpsStopped extends TrackingEvent {
  const TrackingGpsStopped();
}

final class TrackingBackgroundModeToggled extends TrackingEvent {
  const TrackingBackgroundModeToggled(this.isBackgrounded);
  final bool isBackgrounded;

  @override
  List<Object?> get props => [isBackgrounded];
}

final class _SocketStatusChanged extends TrackingEvent {
  const _SocketStatusChanged(this.status);
  final SocketConnectionStatus status;

  @override
  List<Object?> get props => [status];
}

final class _SocketEventReceived extends TrackingEvent {
  const _SocketEventReceived(this.event);
  final SocketEvent event;

  @override
  List<Object?> get props => [event];
}

final class _LocationUpdated extends TrackingEvent {
  const _LocationUpdated(this.point);
  final LocationPoint point;

  @override
  List<Object?> get props => [point];
}

final class _LocationFailed extends TrackingEvent {
  const _LocationFailed(this.errorMessage);
  final String errorMessage;

  @override
  List<Object?> get props => [errorMessage];
}

final class _BufferedCountChanged extends TrackingEvent {
  const _BufferedCountChanged(this.count);
  final int count;

  @override
  List<Object?> get props => [count];
}
