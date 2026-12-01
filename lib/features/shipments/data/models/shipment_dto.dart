import '../../domain/entities/shipment.dart';

/// Data Transfer Object responsible for JSON parsing and domain mapping.
class ShipmentDto {
  const ShipmentDto({
    required this.id,
    required this.customerName,
    required this.destination,
    required this.status,
    required this.etaMinutes,
    required this.amountCents,
    required this.currency,
    required this.driverName,
    required this.updatedAt,
  });

  factory ShipmentDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final customerName = json['customerName'];
    final destination = json['destination'];
    if (id is! String || customerName is! String || destination is! String) {
      throw const FormatException('Missing required shipment string fields.');
    }

    return ShipmentDto(
      id: id,
      customerName: customerName,
      destination: destination,
      status: (json['status'] as String?) ?? 'pending_pickup',
      etaMinutes: (json['etaMinutes'] as num?)?.toInt() ?? 0,
      amountCents: (json['amountCents'] as num?)?.toInt() ?? 0,
      currency: (json['currency'] as String?) ?? 'USD',
      driverName: (json['driverName'] as String?) ?? 'Unassigned',
      updatedAt:
          DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  final String id;
  final String customerName;
  final String destination;
  final String status;
  final int etaMinutes;
  final int amountCents;
  final String currency;
  final String driverName;
  final DateTime updatedAt;

  Shipment toDomain() {
    return Shipment(
      id: id,
      customerName: customerName,
      destination: destination,
      status: ShipmentStatus.fromApi(status),
      etaMinutes: etaMinutes,
      amountCents: amountCents,
      currency: currency,
      driverName: driverName,
      updatedAt: updatedAt,
    );
  }
}
