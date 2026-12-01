import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_architecture_demo/core/error/app_failure.dart';
import 'package:flutter_architecture_demo/core/error/result.dart';
import 'package:flutter_architecture_demo/features/shipments/domain/entities/shipment.dart';
import 'package:flutter_architecture_demo/features/shipments/domain/repositories/shipment_repository.dart';
import 'package:flutter_architecture_demo/features/shipments/domain/usecases/get_shipments_usecase.dart';
import 'package:flutter_architecture_demo/features/shipments/domain/usecases/update_shipment_status_usecase.dart';
import 'package:flutter_architecture_demo/features/shipments/presentation/bloc/shipments_bloc.dart';
import 'package:flutter_architecture_demo/features/shipments/presentation/bloc/shipments_event.dart';
import 'package:flutter_architecture_demo/features/shipments/presentation/bloc/shipments_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockShipmentRepository extends Mock implements ShipmentRepository {}

void main() {
  late _MockShipmentRepository repository;
  late ShipmentsBloc bloc;

  final sampleShipment = Shipment(
    id: 'SHP-1',
    customerName: 'Acme Medical',
    destination: 'San Francisco, CA',
    status: ShipmentStatus.pendingPickup,
    etaMinutes: 20,
    amountCents: 4990,
    currency: 'USD',
    driverName: 'Elena',
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  setUp(() {
    repository = _MockShipmentRepository();
    bloc = ShipmentsBloc(
      getShipments: GetShipmentsUseCase(repository),
      updateShipmentStatus: UpdateShipmentStatusUseCase(repository),
    );
  });

  tearDown(() => bloc.close());

  group('ShipmentsBloc', () {
    blocTest<ShipmentsBloc, ShipmentsState>(
      'emits [loading, loaded] when fetchShipments succeeds',
      build: () {
        when(
          () => repository.fetchShipments(fault: SimulatedRestFault.none),
        ).thenAnswer((_) async => Success([sampleShipment]));
        return bloc;
      },
      act: (b) => b.add(const ShipmentsLoadRequested()),
      expect: () => [
        const ShipmentsState(status: ShipmentsViewStatus.loading),
        ShipmentsState(
          status: ShipmentsViewStatus.loaded,
          shipments: [sampleShipment],
        ),
      ],
    );

    blocTest<ShipmentsBloc, ShipmentsState>(
      'emits [loading, failure] with UnauthorizedFailure on 401 fault',
      build: () {
        when(
          () => repository.fetchShipments(
            fault: SimulatedRestFault.unauthorized,
          ),
        ).thenAnswer((_) async => const Err(UnauthorizedFailure()));
        return bloc;
      },
      act: (b) => b.add(
        const ShipmentsFaultChanged(SimulatedRestFault.unauthorized),
      ),
      expect: () => [
        const ShipmentsState(
          status: ShipmentsViewStatus.loading,
          activeFault: SimulatedRestFault.unauthorized,
        ),
        const ShipmentsState(
          status: ShipmentsViewStatus.failure,
          activeFault: SimulatedRestFault.unauthorized,
          failure: UnauthorizedFailure(),
        ),
      ],
    );

    blocTest<ShipmentsBloc, ShipmentsState>(
      'updates shipment item in place when status update succeeds',
      seed: () => ShipmentsState(
        status: ShipmentsViewStatus.loaded,
        shipments: [sampleShipment],
      ),
      build: () {
        final updated = Shipment(
          id: sampleShipment.id,
          customerName: sampleShipment.customerName,
          destination: sampleShipment.destination,
          status: ShipmentStatus.inTransit,
          etaMinutes: sampleShipment.etaMinutes,
          amountCents: sampleShipment.amountCents,
          currency: sampleShipment.currency,
          driverName: sampleShipment.driverName,
          updatedAt: sampleShipment.updatedAt,
        );
        when(
          () => repository.updateStatus(
            shipmentId: 'SHP-1',
            nextStatus: ShipmentStatus.inTransit,
          ),
        ).thenAnswer((_) async => Success(updated));
        return bloc;
      },
      act: (b) => b.add(
        const ShipmentStatusUpdated(
          shipmentId: 'SHP-1',
          nextStatus: ShipmentStatus.inTransit,
        ),
      ),
      verify: (b) {
        expect(b.state.shipments.single.status, ShipmentStatus.inTransit);
        expect(b.state.updatingShipmentId, isNull);
      },
    );
  });
}
