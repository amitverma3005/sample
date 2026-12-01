import 'dart:async';

import 'package:flutter_architecture_demo/app/app.dart';
import 'package:flutter_architecture_demo/app/config/app_config.dart';
import 'package:flutter_architecture_demo/core/error/result.dart';
import 'package:flutter_architecture_demo/core/network/demo_backend/demo_backend.dart';
import 'package:flutter_architecture_demo/features/payments/domain/repositories/payment_gateway.dart';
import 'package:flutter_architecture_demo/features/shipments/domain/entities/shipment.dart';
import 'package:flutter_architecture_demo/features/shipments/domain/repositories/shipment_repository.dart';
import 'package:flutter_architecture_demo/features/tracking/domain/entities/tracking_entities.dart';
import 'package:flutter_architecture_demo/features/tracking/domain/repositories/tracking_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockShipmentRepo extends Mock implements ShipmentRepository {}

class _MockTrackingRepo extends Mock implements TrackingRepository {}

class _MockPaymentGateway extends Mock implements PaymentGateway {}

void main() {
  late _MockShipmentRepo shipmentRepo;
  late _MockTrackingRepo trackingRepo;
  late _MockPaymentGateway paymentGateway;

  setUp(() {
    AppConfig.resetToDemoMode();
    shipmentRepo = _MockShipmentRepo();
    trackingRepo = _MockTrackingRepo();
    paymentGateway = _MockPaymentGateway();

    when(
      () => shipmentRepo.fetchShipments(fault: SimulatedRestFault.none),
    ).thenAnswer(
      (_) async => Success([
        Shipment(
          id: 'SHP-4091',
          customerName: 'Acme Medical Supply',
          destination: '742 Evergreen Terrace, San Francisco, CA',
          status: ShipmentStatus.inTransit,
          etaMinutes: 14,
          amountCents: 4990,
          currency: 'USD',
          driverName: 'Elena Rostova',
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      ]),
    );

    when(() => trackingRepo.routePreviewPoints).thenReturn(const []);
    when(
      () => trackingRepo.connectionStatusStream,
    ).thenAnswer((_) => const Stream<SocketConnectionStatus>.empty());
    when(
      () => trackingRepo.socketEventsStream,
    ).thenAnswer((_) => const Stream<SocketEvent>.empty());
    when(
      () => trackingRepo.locationStream,
    ).thenAnswer((_) => const Stream<LocationPoint>.empty());
    when(
      () => trackingRepo.bufferedCountStream,
    ).thenAnswer((_) => const Stream<int>.empty());
    when(() => trackingRepo.connectSocket()).thenAnswer((_) async {});
    when(() => trackingRepo.startGpsTracking()).thenAnswer((_) async {});
  });

  testWidgets('App renders all 3 tabs and navigates between them', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ArchitectureDemoApp(
        demoBackend: DemoBackend.create(),
        shipmentRepositoryOverride: shipmentRepo,
        trackingRepositoryOverride: trackingRepo,
        paymentGatewayOverride: paymentGateway,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dispatch & Checkout Demo'), findsOneWidget);
    expect(find.text('SHP-4091'), findsOneWidget);
    expect(find.text('REST & BLoC'), findsOneWidget);
    expect(find.text('WS & GPS'), findsOneWidget);
    expect(find.text('Stripe / Apple Pay'), findsOneWidget);

    await tester.tap(find.text('WS & GPS'));
    await tester.pumpAndSettle();
    expect(find.text('Simulate Drop'), findsOneWidget);
    expect(find.text('Waiting for GPS fix...'), findsOneWidget);

    await tester.tap(find.text('Stripe / Apple Pay'));
    await tester.pumpAndSettle();
    expect(find.text('Pay with Stripe'), findsOneWidget);
    expect(find.text('Apple Pay'), findsOneWidget);
  });
}
