import 'package:flutter/foundation.dart';

import '../../../../app/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/shipment.dart';
import '../../domain/repositories/shipment_repository.dart';
import '../models/shipment_dto.dart';

abstract interface class ShipmentRemoteDataSource {
  Future<List<ShipmentDto>> fetchShipments({
    SimulatedRestFault fault = SimulatedRestFault.none,
  });

  Future<ShipmentDto> updateStatus({
    required String shipmentId,
    required ShipmentStatus nextStatus,
  });
}

class ShipmentRemoteDataSourceImpl implements ShipmentRemoteDataSource {
  ShipmentRemoteDataSourceImpl({
    required this._dioClient,
    required this._config,
  });

  final DioClient _dioClient;
  final AppConfig _config;

  @override
  Future<List<ShipmentDto>> fetchShipments({
    SimulatedRestFault fault = SimulatedRestFault.none,
  }) async {
    if (kIsWeb && _config.useDemoMode) {
      return _webDemoFallback(fault);
    }

    final query = <String, dynamic>{
      if (fault != SimulatedRestFault.none) 'fault': fault.queryValue,
    };

    final response = await _dioClient.get('/shipments', queryParameters: query);
    final body = response.data;
    if (body is! Map<String, dynamic> || body['data'] is! List<dynamic>) {
      throw const FormatException('Expected {"data": [...]} envelope.');
    }

    final items = body['data'] as List<dynamic>;
    return items
        .map((item) => ShipmentDto.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ShipmentDto> updateStatus({
    required String shipmentId,
    required ShipmentStatus nextStatus,
  }) async {
    if (kIsWeb && _config.useDemoMode) {
      return ShipmentDto(
        id: shipmentId,
        customerName: 'Acme Medical Supply',
        destination: '742 Evergreen Terrace, San Francisco, CA',
        status: nextStatus.apiValue,
        etaMinutes: nextStatus == ShipmentStatus.delivered ? 0 : 14,
        amountCents: 4990,
        currency: 'USD',
        driverName: 'Elena Rostova',
        updatedAt: DateTime.now().toUtc(),
      );
    }

    final response = await _dioClient.patch(
      '/shipments/$shipmentId',
      data: {
        'status': nextStatus.apiValue,
        if (nextStatus == ShipmentStatus.delivered) 'etaMinutes': 0,
      },
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Expected {"data": {...}} envelope.');
    }
    return ShipmentDto.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<List<ShipmentDto>> _webDemoFallback(SimulatedRestFault fault) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    switch (fault) {
      case SimulatedRestFault.timeout:
        throw const TimeoutFailure();
      case SimulatedRestFault.unauthorized:
        throw const UnauthorizedFailure();
      case SimulatedRestFault.notFound:
        throw const NotFoundFailure();
      case SimulatedRestFault.serverError:
        throw const ServerFailure(
          statusCode: 503,
          message: 'Simulated 503: Upstream dispatch cluster overloaded.',
        );
      case SimulatedRestFault.malformed:
        throw const ParseFailure();
      case SimulatedRestFault.none:
        return [
          ShipmentDto(
            id: 'SHP-4091',
            customerName: 'Acme Medical Supply',
            destination: '742 Evergreen Terrace, San Francisco, CA',
            status: 'in_transit',
            etaMinutes: 14,
            amountCents: 4990,
            currency: 'USD',
            driverName: 'Elena Rostova',
            updatedAt: DateTime.now().toUtc(),
          ),
          ShipmentDto(
            id: 'SHP-4092',
            customerName: 'Northstar Roasters',
            destination: '215 Market St, Suite 400, San Francisco, CA',
            status: 'pending_pickup',
            etaMinutes: 32,
            amountCents: 2450,
            currency: 'USD',
            driverName: 'Marcus Vance',
            updatedAt: DateTime.now().toUtc(),
          ),
        ];
    }
  }
}
