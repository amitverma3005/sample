import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/usecases/get_shipments_usecase.dart';
import '../../domain/usecases/update_shipment_status_usecase.dart';
import 'shipments_event.dart';
import 'shipments_state.dart';

class ShipmentsBloc extends Bloc<ShipmentsEvent, ShipmentsState> {
  ShipmentsBloc({
    required this._getShipments,
    required this._updateShipmentStatus,
  }) : super(const ShipmentsState()) {
    on<ShipmentsLoadRequested>(_onLoadRequested);
    on<ShipmentsFaultChanged>(_onFaultChanged);
    on<ShipmentStatusUpdated>(_onStatusUpdated);
  }

  final GetShipmentsUseCase _getShipments;
  final UpdateShipmentStatusUseCase _updateShipmentStatus;

  Future<void> _onLoadRequested(
    ShipmentsLoadRequested event,
    Emitter<ShipmentsState> emit,
  ) async {
    final fault = event.fault ?? state.activeFault;
    emit(
      state.copyWith(
        status: ShipmentsViewStatus.loading,
        activeFault: fault,
        clearFailure: true,
        clearTransientError: true,
      ),
    );

    final result = await _getShipments(fault: fault);
    result.fold(
      onSuccess: (shipments) {
        emit(
          state.copyWith(
            status: ShipmentsViewStatus.loaded,
            shipments: shipments,
            clearFailure: true,
          ),
        );
      },
      onFailure: (failure) {
        emit(
          state.copyWith(
            status: ShipmentsViewStatus.failure,
            failure: failure,
          ),
        );
      },
    );
  }

  Future<void> _onFaultChanged(
    ShipmentsFaultChanged event,
    Emitter<ShipmentsState> emit,
  ) async {
    add(ShipmentsLoadRequested(fault: event.fault));
  }

  Future<void> _onStatusUpdated(
    ShipmentStatusUpdated event,
    Emitter<ShipmentsState> emit,
  ) async {
    emit(
      state.copyWith(
        updatingShipmentId: event.shipmentId,
        clearTransientError: true,
      ),
    );

    final result = await _updateShipmentStatus(
      shipmentId: event.shipmentId,
      nextStatus: event.nextStatus,
    );

    result.fold(
      onSuccess: (updated) {
        final nextList = [
          for (final item in state.shipments)
            if (item.id == updated.id) updated else item,
        ];
        emit(
          state.copyWith(
            status: ShipmentsViewStatus.loaded,
            shipments: nextList,
            clearUpdatingId: true,
          ),
        );
      },
      onFailure: (failure) {
        emit(
          state.copyWith(
            clearUpdatingId: true,
            transientError: failure,
          ),
        );
      },
    );
  }
}
