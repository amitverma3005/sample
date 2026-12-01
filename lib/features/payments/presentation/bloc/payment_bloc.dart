import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/payment_entities.dart';
import '../../domain/repositories/payment_gateway.dart';
import 'payment_event.dart';
import 'payment_state.dart';

class PaymentBloc extends Bloc<PaymentEvent, PaymentState> {
  PaymentBloc({required this._gateway})
    : super(const PaymentState()) {
    on<PaymentCheckoutStarted>(_onCheckoutStarted);
    on<PaymentSheetScenarioConfirmed>(_onSheetConfirmed);
    on<PaymentSheetCancelled>(_onSheetCancelled);
    on<Payment3dsChallengeResolved>(_on3dsResolved);
    on<PaymentResetRequested>(_onReset);
  }

  final PaymentGateway _gateway;

  List<PaymentTransitionEntry> _appendLog(
    PaymentLifecycleStatus status,
    String detail,
  ) {
    return [
      ...state.auditTrail,
      PaymentTransitionEntry(
        status: status,
        detail: detail,
        timestamp: DateTime.now(),
      ),
    ];
  }

  Future<void> _onCheckoutStarted(
    PaymentCheckoutStarted event,
    Emitter<PaymentState> emit,
  ) async {
    final idempotencyKey =
        'idem_${event.method.name}_${event.amountCents}_${DateTime.now().millisecondsSinceEpoch}';

    emit(
      state.copyWith(
        status: PaymentLifecycleStatus.creatingIntent,
        amountCents: event.amountCents,
        currency: event.currency,
        orderLabel: event.orderLabel,
        selectedMethod: event.method,
        idempotencyKey: idempotencyKey,
        clearIntent: true,
        clearReceipt: true,
        clearFailure: true,
        clearChallenge: true,
        auditTrail: [
          PaymentTransitionEntry(
            status: PaymentLifecycleStatus.creatingIntent,
            detail:
                'POST /payments/intents (${event.method.label}, key=$idempotencyKey)',
            timestamp: DateTime.now(),
          ),
        ],
      ),
    );

    final result = await _gateway.createPaymentIntent(
      amountCents: event.amountCents,
      currency: event.currency,
      idempotencyKey: idempotencyKey,
    );

    result.fold(
      onSuccess: (intent) {
        emit(
          state.copyWith(
            status: PaymentLifecycleStatus.awaitingConfirmation,
            intent: intent,
            auditTrail: _appendLog(
              PaymentLifecycleStatus.awaitingConfirmation,
              'Intent ${intent.id} minted; presenting ${event.method.label} sheet',
            ),
          ),
        );
      },
      onFailure: (failure) {
        emit(
          state.copyWith(
            status: PaymentLifecycleStatus.failed,
            failure: failure,
            auditTrail: _appendLog(
              PaymentLifecycleStatus.failed,
              'Intent creation failed: ${failure.message}',
            ),
          ),
        );
      },
    );
  }

  Future<void> _onSheetConfirmed(
    PaymentSheetScenarioConfirmed event,
    Emitter<PaymentState> emit,
  ) async {
    final intent = state.intent;
    if (intent == null) return;

    emit(
      state.copyWith(
        status: PaymentLifecycleStatus.confirming,
        clearFailure: true,
        auditTrail: _appendLog(
          PaymentLifecycleStatus.confirming,
          'Confirming ${intent.id} (${event.scenario.label})',
        ),
      ),
    );

    final result = await _gateway.confirmPayment(
      intent: intent,
      method: state.selectedMethod,
      scenario: event.scenario,
    );

    result.fold(
      onSuccess: (outcome) {
        switch (outcome) {
          case PaymentConfirmed(:final receipt):
            emit(
              state.copyWith(
                status: PaymentLifecycleStatus.succeeded,
                receipt: receipt,
                auditTrail: _appendLog(
                  PaymentLifecycleStatus.succeeded,
                  'Captured ${receipt.formattedAmount} (${receipt.chargeId})',
                ),
              ),
            );
          case PaymentActionRequired(:final challengeUrl):
            emit(
              state.copyWith(
                status: PaymentLifecycleStatus.requires3dsAction,
                challengeUrl: challengeUrl,
                auditTrail: _appendLog(
                  PaymentLifecycleStatus.requires3dsAction,
                  '3D Secure / SCA challenge required ($challengeUrl)',
                ),
              ),
            );
        }
      },
      onFailure: (failure) {
        emit(
          state.copyWith(
            status: PaymentLifecycleStatus.failed,
            failure: failure,
            auditTrail: _appendLog(
              PaymentLifecycleStatus.failed,
              '${failure.code ?? 'DECLINED'}: ${failure.message}',
            ),
          ),
        );
      },
    );
  }

  void _onSheetCancelled(
    PaymentSheetCancelled event,
    Emitter<PaymentState> emit,
  ) {
    emit(
      state.copyWith(
        status: PaymentLifecycleStatus.cancelled,
        auditTrail: _appendLog(
          PaymentLifecycleStatus.cancelled,
          'User dismissed ${state.selectedMethod.label} sheet cleanly',
        ),
      ),
    );
  }

  Future<void> _on3dsResolved(
    Payment3dsChallengeResolved event,
    Emitter<PaymentState> emit,
  ) async {
    final intent = state.intent;
    if (intent == null) return;

    emit(
      state.copyWith(
        status: PaymentLifecycleStatus.confirming,
        clearChallenge: true,
        auditTrail: _appendLog(
          PaymentLifecycleStatus.confirming,
          event.approved
              ? '3DS challenge approved; finalizing capture...'
              : '3DS challenge rejected by user',
        ),
      ),
    );

    final result = await _gateway.complete3dsChallenge(
      intent: intent,
      method: state.selectedMethod,
      approved: event.approved,
    );

    result.fold(
      onSuccess: (receipt) {
        emit(
          state.copyWith(
            status: PaymentLifecycleStatus.succeeded,
            receipt: receipt,
            auditTrail: _appendLog(
              PaymentLifecycleStatus.succeeded,
              '3DS verified & captured (${receipt.chargeId})',
            ),
          ),
        );
      },
      onFailure: (failure) {
        emit(
          state.copyWith(
            status: PaymentLifecycleStatus.failed,
            failure: failure,
            auditTrail: _appendLog(
              PaymentLifecycleStatus.failed,
              '3DS failed: ${failure.message}',
            ),
          ),
        );
      },
    );
  }

  void _onReset(
    PaymentResetRequested event,
    Emitter<PaymentState> emit,
  ) {
    emit(
      PaymentState(
        amountCents: state.amountCents,
        currency: state.currency,
        orderLabel: state.orderLabel,
      ),
    );
  }
}
