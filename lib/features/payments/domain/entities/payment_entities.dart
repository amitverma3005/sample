import 'package:equatable/equatable.dart';

enum PaymentMethodType {
  stripeCard('Stripe Card'),
  applePay('Apple Pay');

  const PaymentMethodType(this.label);
  final String label;
}

/// Interactive simulator outcomes matching Stripe's test card matrix.
enum PaymentScenario {
  success('success', '4242 • Approve Payment'),
  requires3dsAction('requires_action', '3DS2 • Require SCA Challenge'),
  cardDeclined('card_declined', '0002 • Card Declined (402)'),
  insufficientFunds('insufficient_funds', '9995 • Insufficient Funds'),
  networkError('network_error', '503 • Gateway Timeout');

  const PaymentScenario(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

class PaymentIntentEntity extends Equatable {
  const PaymentIntentEntity({
    required this.id,
    required this.clientSecret,
    required this.amountCents,
    required this.currency,
    required this.status,
  });

  final String id;
  final String clientSecret;
  final int amountCents;
  final String currency;
  final String status;

  String get formattedAmount =>
      '\$${(amountCents / 100).toStringAsFixed(2)} ${currency.toUpperCase()}';

  @override
  List<Object?> get props => [id, clientSecret, amountCents, currency, status];
}

class PaymentReceipt extends Equatable {
  const PaymentReceipt({
    required this.intentId,
    required this.chargeId,
    required this.amountCents,
    required this.currency,
    required this.method,
    required this.brand,
    required this.last4,
    required this.completedAt,
  });

  final String intentId;
  final String chargeId;
  final int amountCents;
  final String currency;
  final PaymentMethodType method;
  final String brand;
  final String last4;
  final DateTime completedAt;

  String get formattedAmount =>
      '\$${(amountCents / 100).toStringAsFixed(2)} ${currency.toUpperCase()}';

  @override
  List<Object?> get props => [
    intentId,
    chargeId,
    amountCents,
    currency,
    method,
    brand,
    last4,
    completedAt,
  ];
}

sealed class PaymentConfirmationOutcome {
  const PaymentConfirmationOutcome();
}

final class PaymentConfirmed extends PaymentConfirmationOutcome {
  const PaymentConfirmed(this.receipt);
  final PaymentReceipt receipt;
}

final class PaymentActionRequired extends PaymentConfirmationOutcome {
  const PaymentActionRequired({required this.challengeUrl});
  final String challengeUrl;
}
