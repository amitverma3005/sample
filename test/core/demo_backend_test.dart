import 'package:flutter_architecture_demo/app/config/app_config.dart';
import 'package:flutter_architecture_demo/core/error/app_failure.dart';
import 'package:flutter_architecture_demo/core/error/result.dart';
import 'package:flutter_architecture_demo/core/network/demo_backend/demo_backend.dart';
import 'package:flutter_architecture_demo/core/network/dio_client.dart';
import 'package:flutter_architecture_demo/features/payments/data/gateways/payment_gateways.dart';
import 'package:flutter_architecture_demo/features/payments/domain/entities/payment_entities.dart';
import 'package:flutter_architecture_demo/features/shipments/data/datasources/shipment_remote_datasource.dart';
import 'package:flutter_architecture_demo/features/shipments/data/repositories/shipment_repository_impl.dart';
import 'package:flutter_architecture_demo/features/shipments/domain/repositories/shipment_repository.dart';
import 'package:flutter_architecture_demo/features/tracking/data/datasources/websocket_datasource.dart';
import 'package:flutter_architecture_demo/features/tracking/domain/entities/tracking_entities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DemoBackend backend;
  late DioClient dioClient;
  late ShipmentRepositoryImpl shipmentRepo;
  late DemoPaymentGateway paymentGateway;

  setUp(() async {
    AppConfig.resetToDemoMode();
    backend = DemoBackend.create();
    await backend.start();
    dioClient = DioClient(config: AppConfig.instance, demoBackend: backend);
    shipmentRepo = ShipmentRepositoryImpl(
      remoteDataSource: ShipmentRemoteDataSourceImpl(
        dioClient: dioClient,
        config: AppConfig.instance,
      ),
    );
    paymentGateway = DemoPaymentGateway(
      dioClient: dioClient,
      config: AppConfig.instance,
    );
  });

  tearDown(() async {
    await backend.stop();
  });

  test('End-to-end local HTTP server serves shipments and maps faults', () async {
    final ok = await shipmentRepo.fetchShipments();
    expect(ok, isA<Success<dynamic>>());
    ok.fold(
      onSuccess: (list) => expect(list.length, 4),
      onFailure: (f) => fail('Expected success, got $f'),
    );

    final err401 = await shipmentRepo.fetchShipments(
      fault: SimulatedRestFault.unauthorized,
    );
    expect(err401, isA<Err<dynamic>>());
    err401.fold(
      onSuccess: (_) => fail('Expected UnauthorizedFailure'),
      onFailure: (f) => expect(f, isA<UnauthorizedFailure>()),
    );
  });

  test('End-to-end local payment endpoint handles intent + 3DS + capture', () async {
    final intentRes = await paymentGateway.createPaymentIntent(
      amountCents: 4990,
      currency: 'usd',
      idempotencyKey: 'idem_test_1',
    );
    late PaymentIntentEntity intent;
    intentRes.fold(
      onSuccess: (i) => intent = i,
      onFailure: (f) => fail('Intent failed: $f'),
    );

    final confirm3ds = await paymentGateway.confirmPayment(
      intent: intent,
      method: PaymentMethodType.stripeCard,
      scenario: PaymentScenario.requires3dsAction,
    );
    confirm3ds.fold(
      onSuccess: (outcome) => expect(outcome, isA<PaymentActionRequired>()),
      onFailure: (f) => fail('Expected 3DS action, got $f'),
    );

    final finalRes = await paymentGateway.complete3dsChallenge(
      intent: intent,
      method: PaymentMethodType.stripeCard,
      approved: true,
    );
    finalRes.fold(
      onSuccess: (receipt) => expect(receipt.intentId, intent.id),
      onFailure: (f) => fail('Capture failed: $f'),
    );
  });

  test('End-to-end local WebSocket connects and echoes ping -> pong', () async {
    final ws = WebSocketDataSource(
      config: AppConfig.instance,
      demoBackend: backend,
    );
    final events = <SocketEvent>[];
    final sub = ws.eventStream.listen(events.add);

    await ws.connect();
    ws.sendJson({'type': 'ping'});
    await Future<void>.delayed(const Duration(milliseconds: 250));

    expect(events.any((e) => e.type == 'server.welcome'), isTrue);
    expect(events.any((e) => e.type == 'pong'), isTrue);

    await sub.cancel();
    await ws.dispose();
  });
}
