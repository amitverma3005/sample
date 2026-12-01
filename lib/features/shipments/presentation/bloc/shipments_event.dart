import 'package:equatable/equatable.dart';

import '../../domain/entities/shipment.dart';
import '../../domain/repositories/shipment_repository.dart';

sealed class ShipmentsEvent extends Equatable {
  const ShipmentsEvent();

  @override
  List<Object?> get props => [];
}

final class ShipmentsLoadRequested extends ShipmentsEvent {
  const ShipmentsLoadRequested({this.fault});

  final SimulatedRestFault? fault;

  @override
  List<Object?> get props => [fault];
}

final class ShipmentsFaultChanged extends ShipmentsEvent {
  const ShipmentsFaultChanged(this.fault);

  final SimulatedRestFault fault;

  @override
  List<Object?> get props => [fault];
}

final class ShipmentStatusUpdated extends ShipmentsEvent {
  const ShipmentStatusUpdated({
    required this.shipmentId,
    required this.nextStatus,
  });

  final String shipmentId;
  final ShipmentStatus nextStatus;

  @override
  List<Object?> get props => [shipmentId, nextStatus];
}
