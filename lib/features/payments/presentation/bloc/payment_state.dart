import 'package:equatable/equatable.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/payment_entities.dart';

enum PaymentLifecycleStatus {
  idle('Idle'),
  creatingIntent('Creating PaymentIntent'),
  awaitingConfirmation('Awaiting User Sheet'),
  confirming('Confirming Payment'),
  requires3dsAction('3DS / SCA Required'),
  succeeded('Succeeded'),
  cancelled('Cancelled'),
  failed('Failed');

  const PaymentLifecycleStatus(this.label);
  final String label;
}

class PaymentTransitionEntry extends Equatable {
  const PaymentTransitionEntry({
    required this.status,
    required this.detail,
    required this.timestamp,
  });

  final PaymentLifecycleStatus status;
  final String detail;
  final DateTime timestamp;

  @override
  List<Object?> get props => [status, detail, timestamp];
}

class PaymentState extends Equatable {
  const PaymentState({
    this.status = PaymentLifecycleStatus.idle,
    this.amountCents = 4990,
    this.currency = 'usd',
    this.orderLabel = 'Shipment SHP-4091',
    this.selectedMethod = PaymentMethodType.stripeCard,
    this.idempotencyKey,
    this.intent,
    this.challengeUrl,
    this.receipt,
    this.failure,
    this.auditTrail = const [],
  });

  final PaymentLifecycleStatus status;
  final int amountCents;
  final String currency;
  final String orderLabel;
  final PaymentMethodType selectedMethod;
  final String? idempotencyKey;
  final PaymentIntentEntity? intent;
  final String? challengeUrl;
  final PaymentReceipt? receipt;
  final AppFailure? failure;
  final List<PaymentTransitionEntry> auditTrail;

  String get formattedAmount =>
      '\$${(amountCents / 100).toStringAsFixed(2)} ${currency.toUpperCase()}';

  PaymentState copyWith({
    PaymentLifecycleStatus? status,
    int? amountCents,
    String? currency,
    String? orderLabel,
    PaymentMethodType? selectedMethod,
    String? idempotencyKey,
    bool clearIntent = false,
    PaymentIntentEntity? intent,
    String? challengeUrl,
    bool clearChallenge = false,
    PaymentReceipt? receipt,
    bool clearReceipt = false,
    AppFailure? failure,
    bool clearFailure = false,
    List<PaymentTransitionEntry>? auditTrail,
  }) {
    return PaymentState(
      status: status ?? this.status,
      amountCents: amountCents ?? this.amountCents,
      currency: currency ?? this.currency,
      orderLabel: orderLabel ?? this.orderLabel,
      selectedMethod: selectedMethod ?? this.selectedMethod,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      intent: clearIntent ? null : (intent ?? this.intent),
      challengeUrl: clearChallenge
          ? null
          : (challengeUrl ?? this.challengeUrl),
      receipt: clearReceipt ? null : (receipt ?? this.receipt),
      failure: clearFailure ? null : (failure ?? this.failure),
      auditTrail: auditTrail ?? this.auditTrail,
    );
  }

  @override
  List<Object?> get props => [
    status,
    amountCents,
    currency,
    orderLabel,
    selectedMethod,
    idempotencyKey,
    intent,
    challengeUrl,
    receipt,
    failure,
    auditTrail,
  ];
}
