import '../../../../core/error/result.dart';
import '../entities/shipment.dart';
import '../repositories/shipment_repository.dart';

class UpdateShipmentStatusUseCase {
  const UpdateShipmentStatusUseCase(this._repository);

  final ShipmentRepository _repository;

  Future<Result<Shipment>> call({
    required String shipmentId,
    required ShipmentStatus nextStatus,
  }) {
    return _repository.updateStatus(
      shipmentId: shipmentId,
      nextStatus: nextStatus,
    );
  }
}
