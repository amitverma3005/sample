import 'package:equatable/equatable.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/shipment.dart';
import '../../domain/repositories/shipment_repository.dart';

enum ShipmentsViewStatus { initial, loading, loaded, failure }

class ShipmentsState extends Equatable {
  const ShipmentsState({
    this.status = ShipmentsViewStatus.initial,
    this.shipments = const [],
    this.activeFault = SimulatedRestFault.none,
    this.failure,
    this.updatingShipmentId,
    this.transientError,
  });

  final ShipmentsViewStatus status;
  final List<Shipment> shipments;
  final SimulatedRestFault activeFault;
  final AppFailure? failure;
  final String? updatingShipmentId;
  final AppFailure? transientError;

  ShipmentsState copyWith({
    ShipmentsViewStatus? status,
    List<Shipment>? shipments,
    SimulatedRestFault? activeFault,
    AppFailure? failure,
    bool clearFailure = false,
    String? updatingShipmentId,
    bool clearUpdatingId = false,
    AppFailure? transientError,
    bool clearTransientError = false,
  }) {
    return ShipmentsState(
      status: status ?? this.status,
      shipments: shipments ?? this.shipments,
      activeFault: activeFault ?? this.activeFault,
      failure: clearFailure ? null : (failure ?? this.failure),
      updatingShipmentId: clearUpdatingId
          ? null
          : (updatingShipmentId ?? this.updatingShipmentId),
      transientError: clearTransientError
          ? null
          : (transientError ?? this.transientError),
    );
  }

  @override
  List<Object?> get props => [
    status,
    shipments,
    activeFault,
    failure,
    updatingShipmentId,
    transientError,
  ];
}
