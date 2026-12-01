import '../../../../core/error/result.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/shipment.dart';
import '../../domain/repositories/shipment_repository.dart';
import '../datasources/shipment_remote_datasource.dart';

class ShipmentRepositoryImpl implements ShipmentRepository {
  ShipmentRepositoryImpl({required this._remoteDataSource});

  final ShipmentRemoteDataSource _remoteDataSource;
  List<Shipment> _cached = const [];

  @override
  Future<Result<List<Shipment>>> fetchShipments({
    SimulatedRestFault fault = SimulatedRestFault.none,
  }) async {
    try {
      final dtos = await _remoteDataSource.fetchShipments(fault: fault);
      final entities = dtos.map((dto) => dto.toDomain()).toList();
      _cached = entities;
      return Success(entities);
    } catch (error) {
      return Err(DioClient.mapError(error));
    }
  }

  @override
  Future<Result<Shipment>> updateStatus({
    required String shipmentId,
    required ShipmentStatus nextStatus,
  }) async {
    try {
      final dto = await _remoteDataSource.updateStatus(
        shipmentId: shipmentId,
        nextStatus: nextStatus,
      );
      final updated = dto.toDomain();
      _cached = [
        for (final item in _cached)
          if (item.id == updated.id) updated else item,
      ];
      return Success(updated);
    } catch (error) {
      return Err(DioClient.mapError(error));
    }
  }
}
