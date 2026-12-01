import '../../../../core/error/result.dart';
import '../entities/shipment.dart';

/// Optional simulated fault mode for verifying BLoC error handling in the UI.
enum SimulatedRestFault {
  none('', 'Healthy 200 OK'),
  timeout('timeout', 'Timeout (3s)'),
  unauthorized('401', '401 Unauthorized'),
  notFound('404', '404 Not Found'),
  serverError('503', '503 Server Error'),
  malformed('malformed', 'Malformed JSON');

  const SimulatedRestFault(this.queryValue, this.label);

  final String queryValue;
  final String label;
}

abstract interface class ShipmentRepository {
  Future<Result<List<Shipment>>> fetchShipments({
    SimulatedRestFault fault = SimulatedRestFault.none,
  });

  Future<Result<Shipment>> updateStatus({
    required String shipmentId,
    required ShipmentStatus nextStatus,
  });
}
