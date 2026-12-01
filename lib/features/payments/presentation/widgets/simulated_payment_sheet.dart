import 'package:flutter/material.dart';

import '../../domain/entities/payment_entities.dart';

/// Interactive zero-key simulator sheet modeling Stripe PaymentSheet &
/// Apple Pay PKPaymentAuthorizationViewController flows.
class SimulatedPaymentSheet extends StatefulWidget {
  const SimulatedPaymentSheet({
    super.key,
    required this.method,
    required this.amountLabel,
    required this.intentId,
  });

  final PaymentMethodType method;
  final String amountLabel;
  final String intentId;

  @override
  State<SimulatedPaymentSheet> createState() => _SimulatedPaymentSheetState();
}

class _SimulatedPaymentSheetState extends State<SimulatedPaymentSheet> {
  PaymentScenario _selected = PaymentScenario.success;

  @override
  Widget build(BuildContext context) {
    final isApplePay = widget.method == PaymentMethodType.applePay;
    final bgColor = isApplePay ? const Color(0xFF111827) : Colors.white;
    final fgColor = isApplePay ? Colors.white : const Color(0xFF0F172A);

    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade500,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  isApplePay ? Icons.apple : Icons.credit_card_rounded,
                  color: fgColor,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Text(
                  isApplePay
                      ? 'Apple Pay • Simulator Sheet'
                      : 'Stripe PaymentSheet • Simulator',
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  icon: Icon(Icons.close, color: fgColor),
                ),
              ],
            ),
            Text(
              'PaymentIntent: ${widget.intentId}',
              style: TextStyle(
                color: isApplePay ? Colors.grey.shade400 : Colors.grey.shade600,
                fontFamily: 'monospace',
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Choose test card / authorization outcome:',
              style: TextStyle(
                color: fgColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            ...PaymentScenario.values.map((scenario) {
              final active = _selected == scenario;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _selected = scenario),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: active
                            ? const Color(0xFF3B82F6)
                            : Colors.grey.shade400.withValues(alpha: 0.4),
                        width: active ? 1.8 : 1,
                      ),
                      color: active
                          ? const Color(0xFF3B82F6).withValues(alpha: 0.12)
                          : Colors.transparent,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          active
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          size: 18,
                          color: active
                              ? const Color(0xFF3B82F6)
                              : Colors.grey.shade500,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            scenario.label,
                            style: TextStyle(
                              color: fgColor,
                              fontSize: 13,
                              fontWeight: active
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: isApplePay
                      ? Colors.white
                      : const Color(0xFF1D4ED8),
                  foregroundColor: isApplePay ? Colors.black : Colors.white,
                ),
                onPressed: () => Navigator.of(context).pop(_selected),
                child: Text(
                  isApplePay
                      ? 'Authorize with Face ID • ${widget.amountLabel}'
                      : 'Pay ${widget.amountLabel}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
