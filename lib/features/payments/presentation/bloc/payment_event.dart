import 'package:equatable/equatable.dart';

import '../../domain/entities/payment_entities.dart';

sealed class PaymentEvent extends Equatable {
  const PaymentEvent();

  @override
  List<Object?> get props => [];
}

final class PaymentCheckoutStarted extends PaymentEvent {
  const PaymentCheckoutStarted({
    required this.amountCents,
    required this.method,
    this.currency = 'usd',
    this.orderLabel = 'Shipment Dispatch Fee',
  });

  final int amountCents;
  final PaymentMethodType method;
  final String currency;
  final String orderLabel;

  @override
  List<Object?> get props => [amountCents, method, currency, orderLabel];
}

final class PaymentSheetScenarioConfirmed extends PaymentEvent {
  const PaymentSheetScenarioConfirmed(this.scenario);
  final PaymentScenario scenario;

  @override
  List<Object?> get props => [scenario];
}

final class PaymentSheetCancelled extends PaymentEvent {
  const PaymentSheetCancelled();
}

final class Payment3dsChallengeResolved extends PaymentEvent {
  const Payment3dsChallengeResolved({required this.approved});
  final bool approved;

  @override
  List<Object?> get props => [approved];
}

final class PaymentResetRequested extends PaymentEvent {
  const PaymentResetRequested();
}
