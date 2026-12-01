import '../../../../core/error/result.dart';
import '../entities/payment_entities.dart';

abstract interface class PaymentGateway {
  Future<Result<PaymentIntentEntity>> createPaymentIntent({
    required int amountCents,
    required String currency,
    required String idempotencyKey,
  });

  Future<Result<PaymentConfirmationOutcome>> confirmPayment({
    required PaymentIntentEntity intent,
    required PaymentMethodType method,
    PaymentScenario scenario = PaymentScenario.success,
  });

  Future<Result<PaymentReceipt>> complete3dsChallenge({
    required PaymentIntentEntity intent,
    required PaymentMethodType method,
    required bool approved,
  });
}
