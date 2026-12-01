import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_architecture_demo/core/error/app_failure.dart';
import 'package:flutter_architecture_demo/core/error/result.dart';
import 'package:flutter_architecture_demo/features/payments/domain/entities/payment_entities.dart';
import 'package:flutter_architecture_demo/features/payments/domain/repositories/payment_gateway.dart';
import 'package:flutter_architecture_demo/features/payments/presentation/bloc/payment_bloc.dart';
import 'package:flutter_architecture_demo/features/payments/presentation/bloc/payment_event.dart';
import 'package:flutter_architecture_demo/features/payments/presentation/bloc/payment_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockPaymentGateway extends Mock implements PaymentGateway {}

void main() {
  late _MockPaymentGateway gateway;
  late PaymentBloc bloc;

  const intent = PaymentIntentEntity(
    id: 'pi_test_1',
    clientSecret: 'pi_test_1_secret_abc',
    amountCents: 4990,
    currency: 'usd',
    status: 'requires_payment_method',
  );

  final receipt = PaymentReceipt(
    intentId: 'pi_test_1',
    chargeId: 'ch_test_1',
    amountCents: 4990,
    currency: 'usd',
    method: PaymentMethodType.applePay,
    brand: 'Apple Pay',
    last4: '8812',
    completedAt: DateTime.utc(2026, 1, 1),
  );

  setUpAll(() {
    registerFallbackValue(intent);
    registerFallbackValue(PaymentMethodType.stripeCard);
    registerFallbackValue(PaymentScenario.success);
  });

  setUp(() {
    gateway = _MockPaymentGateway();
    bloc = PaymentBloc(gateway: gateway);
  });

  tearDown(() => bloc.close());

  group('PaymentBloc', () {
    blocTest<PaymentBloc, PaymentState>(
      'transitions through creatingIntent -> awaitingConfirmation -> confirming -> succeeded',
      build: () {
        when(
          () => gateway.createPaymentIntent(
            amountCents: 4990,
            currency: 'usd',
            idempotencyKey: any(named: 'idempotencyKey'),
          ),
        ).thenAnswer((_) async => const Success(intent));
        when(
          () => gateway.confirmPayment(
            intent: intent,
            method: PaymentMethodType.applePay,
            scenario: PaymentScenario.success,
          ),
        ).thenAnswer((_) async => Success(PaymentConfirmed(receipt)));
        return bloc;
      },
      act: (b) async {
        b.add(
          const PaymentCheckoutStarted(
            amountCents: 4990,
            method: PaymentMethodType.applePay,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        b.add(const PaymentSheetScenarioConfirmed(PaymentScenario.success));
      },
      verify: (b) {
        expect(b.state.status, PaymentLifecycleStatus.succeeded);
        expect(b.state.receipt, receipt);
        expect(b.state.auditTrail.length, 4);
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'handles 3DS SCA challenge and completes capture on approval',
      build: () {
        when(
          () => gateway.createPaymentIntent(
            amountCents: 4990,
            currency: 'usd',
            idempotencyKey: any(named: 'idempotencyKey'),
          ),
        ).thenAnswer((_) async => const Success(intent));
        when(
          () => gateway.confirmPayment(
            intent: intent,
            method: PaymentMethodType.stripeCard,
            scenario: PaymentScenario.requires3dsAction,
          ),
        ).thenAnswer(
          (_) async => const Success(
            PaymentActionRequired(challengeUrl: 'https://3ds.test/challenge'),
          ),
        );
        when(
          () => gateway.complete3dsChallenge(
            intent: intent,
            method: PaymentMethodType.stripeCard,
            approved: true,
          ),
        ).thenAnswer((_) async => Success(receipt));
        return bloc;
      },
      act: (b) async {
        b.add(
          const PaymentCheckoutStarted(
            amountCents: 4990,
            method: PaymentMethodType.stripeCard,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        b.add(
          const PaymentSheetScenarioConfirmed(
            PaymentScenario.requires3dsAction,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        b.add(const Payment3dsChallengeResolved(approved: true));
      },
      verify: (b) {
        expect(b.state.status, PaymentLifecycleStatus.succeeded);
        expect(b.state.receipt, receipt);
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'emits cancelled when user dismisses payment sheet',
      seed: () => const PaymentState(
        status: PaymentLifecycleStatus.awaitingConfirmation,
        intent: intent,
      ),
      build: () => bloc,
      act: (b) => b.add(const PaymentSheetCancelled()),
      verify: (b) {
        expect(b.state.status, PaymentLifecycleStatus.cancelled);
        expect(b.state.failure, isNull);
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'emits failed with PaymentFailure on card decline',
      seed: () => const PaymentState(
        status: PaymentLifecycleStatus.awaitingConfirmation,
        intent: intent,
      ),
      build: () {
        when(
          () => gateway.confirmPayment(
            intent: intent,
            method: PaymentMethodType.stripeCard,
            scenario: PaymentScenario.cardDeclined,
          ),
        ).thenAnswer(
          (_) async => const Err(
            PaymentFailure(
              message: 'Declined',
              code: 'card_declined',
              reason: PaymentFailureReason.cardDeclined,
            ),
          ),
        );
        return bloc;
      },
      act: (b) => b.add(
        const PaymentSheetScenarioConfirmed(PaymentScenario.cardDeclined),
      ),
      verify: (b) {
        expect(b.state.status, PaymentLifecycleStatus.failed);
        expect(b.state.failure, isA<PaymentFailure>());
      },
    );
  });
}
