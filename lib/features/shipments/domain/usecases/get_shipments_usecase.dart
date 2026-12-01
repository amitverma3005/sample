import '../../../../core/error/result.dart';
import '../entities/shipment.dart';
import '../repositories/shipment_repository.dart';

class GetShipmentsUseCase {
  const GetShipmentsUseCase(this._repository);

  final ShipmentRepository _repository;

  Future<Result<List<Shipment>>> call({
    SimulatedRestFault fault = SimulatedRestFault.none,
  }) {
    return _repository.fetchShipments(fault: fault);
  }
}
