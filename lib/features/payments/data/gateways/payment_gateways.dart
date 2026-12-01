import 'package:flutter/foundation.dart';

import '../../../../app/config/app_config.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/payment_entities.dart';
import '../../domain/repositories/payment_gateway.dart';

/// Switches cleanly between [DemoPaymentGateway] (zero-key simulator mode)
/// and [StripeApiPaymentGateway] (when real Stripe/Apple Pay keys are passed
/// via `AppConfig.configure(...)`).
class AdaptivePaymentGateway implements PaymentGateway {
  AdaptivePaymentGateway({
    required this._config,
    required this._demoGateway,
    required this._liveGateway,
  });

  final AppConfig _config;
  final DemoPaymentGateway _demoGateway;
  final StripeApiPaymentGateway _liveGateway;

  PaymentGateway get _active =>
      _config.hasLiveStripeConfig ? _liveGateway : _demoGateway;

  @override
  Future<Result<PaymentIntentEntity>> createPaymentIntent({
    required int amountCents,
    required String currency,
    required String idempotencyKey,
  }) => _active.createPaymentIntent(
    amountCents: amountCents,
    currency: currency,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<Result<PaymentConfirmationOutcome>> confirmPayment({
    required PaymentIntentEntity intent,
    required PaymentMethodType method,
    PaymentScenario scenario = PaymentScenario.success,
  }) => _active.confirmPayment(
    intent: intent,
    method: method,
    scenario: scenario,
  );

  @override
  Future<Result<PaymentReceipt>> complete3dsChallenge({
    required PaymentIntentEntity intent,
    required PaymentMethodType method,
    required bool approved,
  }) => _active.complete3dsChallenge(
    intent: intent,
    method: method,
    approved: approved,
  );
}

/// Zero-key simulator gateway executing real HTTP POST calls against the local
/// loopback server `/api/v1/payments/intents` (with a web fallback).
class DemoPaymentGateway implements PaymentGateway {
  DemoPaymentGateway({required this._dioClient, required this._config});

  final DioClient _dioClient;
  final AppConfig _config;

  @override
  Future<Result<PaymentIntentEntity>> createPaymentIntent({
    required int amountCents,
    required String currency,
    required String idempotencyKey,
  }) async {
    if (kIsWeb && _config.useDemoMode) {
      await Future<void>.delayed(const Duration(milliseconds: 280));
      final ts = DateTime.now().millisecondsSinceEpoch;
      return Success(
        PaymentIntentEntity(
          id: 'pi_web_$ts',
          clientSecret: 'pi_web_${ts}_secret_demo',
          amountCents: amountCents,
          currency: currency,
          status: 'requires_payment_method',
        ),
      );
    }

    try {
      final response = await _dioClient.post(
        '/payments/intents',
        data: {'amount': amountCents, 'currency': currency},
        headers: {'Idempotency-Key': idempotencyKey},
      );
      final data = response.data as Map<String, dynamic>;
      return Success(
        PaymentIntentEntity(
          id: data['id'] as String,
          clientSecret: data['client_secret'] as String,
          amountCents: (data['amount'] as num).toInt(),
          currency: data['currency'] as String,
          status: data['status'] as String,
        ),
      );
    } catch (err) {
      return Err(DioClient.mapError(err));
    }
  }

  @override
  Future<Result<PaymentConfirmationOutcome>> confirmPayment({
    required PaymentIntentEntity intent,
    required PaymentMethodType method,
    PaymentScenario scenario = PaymentScenario.success,
  }) async {
    if (kIsWeb && _config.useDemoMode) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      return _webConfirmFallback(intent, method, scenario);
    }

    try {
      final response = await _dioClient.post(
        '/payments/intents/${intent.id}/confirm',
        data: {
          'amount': intent.amountCents,
          'currency': intent.currency,
          'method': method == PaymentMethodType.applePay ? 'apple_pay' : 'card',
          'brand': method == PaymentMethodType.applePay ? 'Apple Pay' : 'Visa',
          'last4': method == PaymentMethodType.applePay ? '8812' : '4242',
          'scenario': scenario.apiValue,
        },
      );
      final data = response.data as Map<String, dynamic>;
      final status = data['status'] as String?;

      if (status == 'requires_action') {
        final nextAction = data['next_action'] as Map<String, dynamic>?;
        return Success(
          PaymentActionRequired(
            challengeUrl:
                (nextAction?['challenge_url'] as String?) ??
                'https://hooks.stripe.com/3d_secure_2/demo',
          ),
        );
      }

      final details =
          data['payment_method_details'] as Map<String, dynamic>? ?? const {};
      return Success(
        PaymentConfirmed(
          PaymentReceipt(
            intentId: intent.id,
            chargeId: (data['charge_id'] as String?) ?? 'ch_demo',
            amountCents: intent.amountCents,
            currency: intent.currency,
            method: method,
            brand: (details['brand'] as String?) ?? 'Visa',
            last4: (details['last4'] as String?) ?? '4242',
            completedAt: DateTime.now().toUtc(),
          ),
        ),
      );
    } catch (err) {
      return Err(DioClient.mapError(err));
    }
  }

  @override
  Future<Result<PaymentReceipt>> complete3dsChallenge({
    required PaymentIntentEntity intent,
    required PaymentMethodType method,
    required bool approved,
  }) async {
    if (!approved) {
      return const Err(
        PaymentFailure(
          message: '3D Secure authentication failed or was rejected by issuer.',
          code: '3ds_authentication_failed',
          reason: PaymentFailureReason.authenticationFailed,
        ),
      );
    }

    final result = await confirmPayment(
      intent: intent,
      method: method,
      scenario: PaymentScenario.success,
    );
    return result.fold(
      onSuccess: (outcome) => switch (outcome) {
        PaymentConfirmed(:final receipt) => Success(receipt),
        PaymentActionRequired() => const Err(
          PaymentFailure(
            message: 'Unexpected secondary 3DS challenge.',
            reason: PaymentFailureReason.authenticationFailed,
          ),
        ),
      },
      onFailure: Err.new,
    );
  }

  Result<PaymentConfirmationOutcome> _webConfirmFallback(
    PaymentIntentEntity intent,
    PaymentMethodType method,
    PaymentScenario scenario,
  ) {
    switch (scenario) {
      case PaymentScenario.requires3dsAction:
        return const Success(
          PaymentActionRequired(
            challengeUrl: 'https://hooks.stripe.com/3d_secure_2/demo',
          ),
        );
      case PaymentScenario.cardDeclined:
        return const Err(
          PaymentFailure(
            message: 'Your card was declined by the issuing bank.',
            code: 'card_declined',
            reason: PaymentFailureReason.cardDeclined,
          ),
        );
      case PaymentScenario.insufficientFunds:
        return const Err(
          PaymentFailure(
            message: 'Your card has insufficient funds.',
            code: 'insufficient_funds',
            reason: PaymentFailureReason.insufficientFunds,
          ),
        );
      case PaymentScenario.networkError:
        return const Err(
          ServerFailure(
            statusCode: 503,
            message: 'Payment processor temporarily unreachable.',
          ),
        );
      case PaymentScenario.success:
        return Success(
          PaymentConfirmed(
            PaymentReceipt(
              intentId: intent.id,
              chargeId: 'ch_web_${DateTime.now().millisecondsSinceEpoch}',
              amountCents: intent.amountCents,
              currency: intent.currency,
              method: method,
              brand: method == PaymentMethodType.applePay
                  ? 'Apple Pay'
                  : 'Visa',
              last4: method == PaymentMethodType.applePay ? '8812' : '4242',
              completedAt: DateTime.now().toUtc(),
            ),
          ),
        );
    }
  }
}

/// Live Stripe & Apple Pay gateway wired via [AppConfig.configure].
///
/// Calls your merchant backend endpoint (`AppConfig.stripeBackendEndpoint`) to
/// mint `PaymentIntent` client secrets and confirm Apple Pay / PaymentSheet
/// tokens without embedding Stripe secret keys in the mobile binary.
class StripeApiPaymentGateway implements PaymentGateway {
  StripeApiPaymentGateway({
    required this._dioClient,
    required this._config,
  });

  final DioClient _dioClient;
  final AppConfig _config;

  @override
  Future<Result<PaymentIntentEntity>> createPaymentIntent({
    required int amountCents,
    required String currency,
    required String idempotencyKey,
  }) async {
    try {
      final response = await _dioClient.post(
        _config.stripeBackendEndpoint,
        data: {
          'amount': amountCents,
          'currency': currency,
          'publishableKeyHint': _config.stripePublishableKey.substring(
            0,
            _config.stripePublishableKey.length.clamp(0, 12),
          ),
          'appleMerchantId': _config.appleMerchantId,
        },
        headers: {'Idempotency-Key': idempotencyKey},
      );
      final data = response.data as Map<String, dynamic>;
      return Success(
        PaymentIntentEntity(
          id: data['id'] as String,
          clientSecret: data['client_secret'] as String,
          amountCents: (data['amount'] as num).toInt(),
          currency: data['currency'] as String,
          status: (data['status'] as String?) ?? 'requires_payment_method',
        ),
      );
    } catch (err) {
      return Err(DioClient.mapError(err));
    }
  }

  @override
  Future<Result<PaymentConfirmationOutcome>> confirmPayment({
    required PaymentIntentEntity intent,
    required PaymentMethodType method,
    PaymentScenario scenario = PaymentScenario.success,
  }) async {
    try {
      // Production integration point:
      // 1. For Stripe Card: `await Stripe.instance.initPaymentSheet(...)`
      //    followed by `await Stripe.instance.presentPaymentSheet()`.
      // 2. For Apple Pay: `await Stripe.instance.presentApplePay(...)`
      //    followed by `confirmApplePayPayment(intent.clientSecret)`.
      final response = await _dioClient.post(
        '${_config.stripeBackendEndpoint}/${intent.id}/confirm',
        data: {
          'client_secret': intent.clientSecret,
          'method': method.name,
          'apple_merchant_id': _config.appleMerchantId,
        },
      );
      final data = response.data as Map<String, dynamic>;
      return Success(
        PaymentConfirmed(
          PaymentReceipt(
            intentId: intent.id,
            chargeId: (data['charge_id'] as String?) ?? 'ch_live',
            amountCents: intent.amountCents,
            currency: intent.currency,
            method: method,
            brand: (data['brand'] as String?) ?? method.label,
            last4: (data['last4'] as String?) ?? '0000',
            completedAt: DateTime.now().toUtc(),
          ),
        ),
      );
    } catch (err) {
      return Err(DioClient.mapError(err));
    }
  }

  @override
  Future<Result<PaymentReceipt>> complete3dsChallenge({
    required PaymentIntentEntity intent,
    required PaymentMethodType method,
    required bool approved,
  }) async {
    if (!approved) {
      return const Err(
        PaymentFailure(
          message: '3DS verification cancelled or failed.',
          reason: PaymentFailureReason.authenticationFailed,
        ),
      );
    }
    final outcome = await confirmPayment(intent: intent, method: method);
    return outcome.fold(
      onSuccess: (res) => switch (res) {
        PaymentConfirmed(:final receipt) => Success(receipt),
        PaymentActionRequired() => const Err(
          PaymentFailure(
            message: '3DS challenge still incomplete.',
            reason: PaymentFailureReason.authenticationFailed,
          ),
        ),
      },
      onFailure: Err.new,
    );
  }
}
