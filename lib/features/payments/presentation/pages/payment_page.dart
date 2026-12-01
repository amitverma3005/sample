import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/payment_entities.dart';
import '../bloc/payment_bloc.dart';
import '../bloc/payment_event.dart';
import '../bloc/payment_state.dart';
import '../widgets/simulated_payment_sheet.dart';

class PaymentPage extends StatelessWidget {
  const PaymentPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PaymentBloc, PaymentState>(
      listenWhen: (prev, curr) => prev.status != curr.status,
      listener: (context, state) async {
        if (state.status == PaymentLifecycleStatus.awaitingConfirmation &&
            state.intent != null) {
          final bloc = context.read<PaymentBloc>();
          final selected = await showModalBottomSheet<PaymentScenario>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => SimulatedPaymentSheet(
              method: state.selectedMethod,
              amountLabel: state.formattedAmount,
              intentId: state.intent!.id,
            ),
          );
          if (!context.mounted) return;
          if (selected == null) {
            bloc.add(const PaymentSheetCancelled());
          } else {
            bloc.add(PaymentSheetScenarioConfirmed(selected));
          }
        } else if (state.status == PaymentLifecycleStatus.requires3dsAction) {
          final bloc = context.read<PaymentBloc>();
          final approved = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (dialogCtx) => AlertDialog(
              title: const Text('3D Secure / SCA Challenge'),
              content: Text(
                'Issuing bank requested Strong Customer Authentication.\n\n'
                'Challenge URL: ${state.challengeUrl ?? ''}',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: const Text('Fail / Reject'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(true),
                  child: const Text('Approve Challenge'),
                ),
              ],
            ),
          );
          if (!context.mounted) return;
          bloc.add(Payment3dsChallengeResolved(approved: approved ?? false));
        }
      },
      builder: (context, state) {
        final isBusy =
            state.status == PaymentLifecycleStatus.creatingIntent ||
            state.status == PaymentLifecycleStatus.confirming;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _PaymentPipelineCard(state: state),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.orderLabel,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Total Due: ${state.formattedAmount}',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Launch Stripe PaymentSheet or Apple Pay directly in the simulator (no keys required). Test 3DS challenges, declines, cancellations, and captures.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: isBusy
                                ? null
                                : () => context.read<PaymentBloc>().add(
                                    PaymentCheckoutStarted(
                                      amountCents: state.amountCents,
                                      method: PaymentMethodType.stripeCard,
                                      orderLabel: state.orderLabel,
                                    ),
                                  ),
                            icon: const Icon(Icons.credit_card),
                            label: const Text('Pay with Stripe'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.black,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: isBusy
                                ? null
                                : () => context.read<PaymentBloc>().add(
                                    PaymentCheckoutStarted(
                                      amountCents: state.amountCents,
                                      method: PaymentMethodType.applePay,
                                      orderLabel: state.orderLabel,
                                    ),
                                  ),
                            icon: const Icon(Icons.apple),
                            label: const Text('Apple Pay'),
                          ),
                        ),
                      ],
                    ),
                    if (isBusy) ...[
                      const SizedBox(height: 14),
                      const LinearProgressIndicator(),
                    ],
                  ],
                ),
              ),
            ),
            if (state.receipt != null) ...[
              const SizedBox(height: 12),
              _ReceiptCard(receipt: state.receipt!),
            ],
            if (state.failure != null) ...[
              const SizedBox(height: 12),
              Card(
                color: Colors.red.shade50,
                child: ListTile(
                  leading: Icon(Icons.error_outline, color: Colors.red.shade700),
                  title: Text(
                    state.failure!.code ?? 'PAYMENT_ERROR',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.red.shade800,
                    ),
                  ),
                  subtitle: Text(state.failure!.message),
                  trailing: TextButton(
                    onPressed: () => context.read<PaymentBloc>().add(
                      const PaymentResetRequested(),
                    ),
                    child: const Text('Reset'),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Payment-State Audit Trail',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                if (state.auditTrail.isNotEmpty)
                  TextButton(
                    onPressed: () => context.read<PaymentBloc>().add(
                      const PaymentResetRequested(),
                    ),
                    child: const Text('Clear'),
                  ),
              ],
            ),
            Card(
              child: state.auditTrail.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Start a checkout above to inspect PaymentIntent & state transitions.',
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: state.auditTrail.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: Colors.grey.shade200),
                      itemBuilder: (context, index) {
                        final entry = state.auditTrail[index];
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 12,
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          title: Text(
                            entry.status.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            entry.detail,
                            style: const TextStyle(fontSize: 12),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _PaymentPipelineCard extends StatelessWidget {
  const _PaymentPipelineCard({required this.state});

  final PaymentState state;

  @override
  Widget build(BuildContext context) {
    final color = switch (state.status) {
      PaymentLifecycleStatus.succeeded => Colors.green.shade700,
      PaymentLifecycleStatus.failed => Colors.red.shade700,
      PaymentLifecycleStatus.cancelled => Colors.grey.shade700,
      PaymentLifecycleStatus.requires3dsAction => Colors.amber.shade800,
      PaymentLifecycleStatus.idle => Colors.blueGrey.shade700,
      _ => Colors.blue.shade700,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.verified_user_outlined, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'State: ${state.status.label}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: color),
                  ),
                  if (state.idempotencyKey != null)
                    Text(
                      'Idempotency-Key: ${state.idempotencyKey}',
                      style: TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.receipt});

  final PaymentReceipt receipt;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green.shade700),
                const SizedBox(width: 8),
                Text(
                  'Payment Captured',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Colors.green.shade800,
                  ),
                ),
                const Spacer(),
                Text(
                  receipt.formattedAmount,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Method: ${receipt.method.label} (${receipt.brand} •••• ${receipt.last4})',
              style: const TextStyle(fontSize: 13),
            ),
            Text(
              'Intent: ${receipt.intentId} • Charge: ${receipt.chargeId}',
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
