import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/tracking_entities.dart';
import '../../domain/repositories/tracking_repository.dart';

part 'tracking_event.dart';
part 'tracking_state.dart';

class TrackingBloc extends Bloc<TrackingEvent, TrackingState> {
  TrackingBloc({required TrackingRepository repository})
    : _repository = repository,
      super(TrackingState(routePreview: repository.routePreviewPoints)) {
    on<TrackingInitialized>(_onInitialized);
    on<TrackingSocketConnectRequested>(_onConnectRequested);
    on<TrackingSocketDisconnectRequested>(_onDisconnectRequested);
    on<TrackingSocketDropSimulated>(_onDropSimulated);
    on<TrackingPingRequested>(_onPingRequested);
    on<TrackingMessageSent>(_onMessageSent);
    on<TrackingGpsStarted>(_onGpsStarted);
    on<TrackingGpsStopped>(_onGpsStopped);
    on<TrackingBackgroundModeToggled>(_onBackgroundToggled);

    // Internal stream bridge events
    on<_SocketStatusChanged>(
      (e, emit) => emit(state.copyWith(connectionStatus: e.status)),
    );
    on<_SocketEventReceived>((e, emit) {
      final updated = [e.event, ...state.socketLogs].take(40).toList();
      emit(state.copyWith(socketLogs: updated));
    });
    on<_LocationUpdated>((e, emit) {
      final updatedBreadcrumbs = [...state.breadcrumbs, e.point];
      if (updatedBreadcrumbs.length > 60) {
        updatedBreadcrumbs.removeAt(0);
      }
      emit(
        state.copyWith(
          currentLocation: e.point,
          breadcrumbs: updatedBreadcrumbs,
          clearGpsError: true,
        ),
      );
    });
    on<_LocationFailed>((e, emit) {
      emit(state.copyWith(gpsError: e.errorMessage, isGpsActive: false));
    });
    on<_BufferedCountChanged>((e, emit) {
      emit(state.copyWith(bufferedCount: e.count));
    });
  }

  final TrackingRepository _repository;
  StreamSubscription<SocketConnectionStatus>? _statusSub;
  StreamSubscription<SocketEvent>? _eventSub;
  StreamSubscription<LocationPoint>? _locationSub;
  StreamSubscription<int>? _bufferSub;

  Future<void> _onInitialized(
    TrackingInitialized event,
    Emitter<TrackingState> emit,
  ) async {
    await _statusSub?.cancel();
    await _eventSub?.cancel();
    await _locationSub?.cancel();
    await _bufferSub?.cancel();

    _statusSub = _repository.connectionStatusStream.listen(
      (s) => add(_SocketStatusChanged(s)),
    );
    _eventSub = _repository.socketEventsStream.listen(
      (ev) => add(_SocketEventReceived(ev)),
    );
    _locationSub = _repository.locationStream.listen(
      (pt) => add(_LocationUpdated(pt)),
      onError: (Object err) => add(_LocationFailed(err.toString())),
    );
    _bufferSub = _repository.bufferedCountStream.listen(
      (count) => add(_BufferedCountChanged(count)),
    );

    await _repository.connectSocket();
    emit(state.copyWith(isGpsActive: true));
    await _repository.startGpsTracking();
  }

  Future<void> _onConnectRequested(
    TrackingSocketConnectRequested event,
    Emitter<TrackingState> emit,
  ) => _repository.connectSocket();

  Future<void> _onDisconnectRequested(
    TrackingSocketDisconnectRequested event,
    Emitter<TrackingState> emit,
  ) => _repository.disconnectSocket();

  Future<void> _onDropSimulated(
    TrackingSocketDropSimulated event,
    Emitter<TrackingState> emit,
  ) => _repository.simulateUnexpectedSocketDrop();

  void _onPingRequested(
    TrackingPingRequested event,
    Emitter<TrackingState> emit,
  ) => _repository.sendPing();

  void _onMessageSent(
    TrackingMessageSent event,
    Emitter<TrackingState> emit,
  ) {
    if (event.message.trim().isEmpty) return;
    _repository.sendDispatchMessage(event.message.trim());
  }

  Future<void> _onGpsStarted(
    TrackingGpsStarted event,
    Emitter<TrackingState> emit,
  ) async {
    emit(state.copyWith(isGpsActive: true, clearGpsError: true));
    await _repository.startGpsTracking();
  }

  Future<void> _onGpsStopped(
    TrackingGpsStopped event,
    Emitter<TrackingState> emit,
  ) async {
    await _repository.stopGpsTracking();
    emit(state.copyWith(isGpsActive: false));
  }

  void _onBackgroundToggled(
    TrackingBackgroundModeToggled event,
    Emitter<TrackingState> emit,
  ) {
    _repository.setAppBackgrounded(event.isBackgrounded);
    emit(state.copyWith(isBackgrounded: event.isBackgrounded));
  }

  @override
  Future<void> close() async {
    await _statusSub?.cancel();
    await _eventSub?.cancel();
    await _locationSub?.cancel();
    await _bufferSub?.cancel();
    return super.close();
  }
}
