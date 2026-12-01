import 'package:equatable/equatable.dart';

enum ShipmentStatus {
  pendingPickup('pending_pickup', 'Pending Pickup'),
  inTransit('in_transit', 'In Transit'),
  delayed('delayed', 'Delayed'),
  delivered('delivered', 'Delivered');

  const ShipmentStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ShipmentStatus fromApi(String raw) {
    return ShipmentStatus.values.firstWhere(
      (s) => s.apiValue == raw,
      orElse: () => ShipmentStatus.pendingPickup,
    );
  }
}

/// Pure Domain entity decoupled from JSON/DTO serialization details.
class Shipment extends Equatable {
  const Shipment({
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

  final String id;
  final String customerName;
  final String destination;
  final ShipmentStatus status;
  final int etaMinutes;
  final int amountCents;
  final String currency;
  final String driverName;
  final DateTime updatedAt;

  String get formattedAmount {
    final dollars = (amountCents / 100).toStringAsFixed(2);
    return '\$$dollars $currency';
  }

  @override
  List<Object?> get props => [
    id,
    customerName,
    destination,
    status,
    etaMinutes,
    amountCents,
    currency,
    driverName,
    updatedAt,
  ];
}
