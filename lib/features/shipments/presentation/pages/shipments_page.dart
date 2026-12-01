import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/shipment.dart';
import '../../domain/repositories/shipment_repository.dart';
import '../bloc/shipments_bloc.dart';
import '../bloc/shipments_event.dart';
import '../bloc/shipments_state.dart';

class ShipmentsPage extends StatelessWidget {
  const ShipmentsPage({super.key, this.onPayShipment});

  final void Function(Shipment shipment)? onPayShipment;

  @override
  Widget build(BuildContext context) {
    return BlocListener<ShipmentsBloc, ShipmentsState>(
      listenWhen: (prev, curr) =>
          curr.transientError != null &&
          curr.transientError != prev.transientError,
      listener: (context, state) {
        final err = state.transientError;
        if (err == null) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${err.code ?? 'ERROR'}: ${err.message}'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      },
      child: Column(
        children: [
          _FaultInjectorBar(),
          Expanded(
            child: BlocBuilder<ShipmentsBloc, ShipmentsState>(
              builder: (context, state) {
                if (state.status == ShipmentsViewStatus.initial ||
                    state.status == ShipmentsViewStatus.loading) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Fetching shipments via Dio REST client...'),
                      ],
                    ),
                  );
                }

                if (state.status == ShipmentsViewStatus.failure &&
                    state.failure != null) {
                  return _FailureView(
                    failure: state.failure!,
                    onRetry: () => context.read<ShipmentsBloc>().add(
                      const ShipmentsLoadRequested(),
                    ),
                    onResetHealthy: () => context.read<ShipmentsBloc>().add(
                      const ShipmentsFaultChanged(SimulatedRestFault.none),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    context.read<ShipmentsBloc>().add(
                      const ShipmentsLoadRequested(),
                    );
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: state.shipments.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final shipment = state.shipments[index];
                      return _ShipmentCard(
                        shipment: shipment,
                        isUpdating: state.updatingShipmentId == shipment.id,
                        onAdvanceStatus: () {
                          final next = switch (shipment.status) {
                            ShipmentStatus.pendingPickup =>
                              ShipmentStatus.inTransit,
                            ShipmentStatus.inTransit ||
                            ShipmentStatus.delayed => ShipmentStatus.delivered,
                            ShipmentStatus.delivered =>
                              ShipmentStatus.pendingPickup,
                          };
                          context.read<ShipmentsBloc>().add(
                            ShipmentStatusUpdated(
                              shipmentId: shipment.id,
                              nextStatus: next,
                            ),
                          );
                        },
                        onPay: onPayShipment != null
                            ? () => onPayShipment!(shipment)
                            : null,
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FaultInjectorBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ShipmentsBloc, ShipmentsState>(
      buildWhen: (prev, curr) => prev.activeFault != curr.activeFault,
      builder: (context, state) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'REST + BLoC Error Handling Tester',
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: SimulatedRestFault.values.map((fault) {
                    final selected = state.activeFault == fault;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(fault.label),
                        selected: selected,
                        onSelected: (_) => context.read<ShipmentsBloc>().add(
                          ShipmentsFaultChanged(fault),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ShipmentCard extends StatelessWidget {
  const _ShipmentCard({
    required this.shipment,
    required this.isUpdating,
    required this.onAdvanceStatus,
    this.onPay,
  });

  final Shipment shipment;
  final bool isUpdating;
  final VoidCallback onAdvanceStatus;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final (badgeColor, badgeBg) = switch (shipment.status) {
      ShipmentStatus.delivered => (
        const Color(0xFF065F46),
        const Color(0xFFD1FAE5),
      ),
      ShipmentStatus.inTransit => (
        const Color(0xFF1E40AF),
        const Color(0xFFDBEAFE),
      ),
      ShipmentStatus.delayed => (
        const Color(0xFF991B1B),
        const Color(0xFFFEE2E2),
      ),
      ShipmentStatus.pendingPickup => (
        const Color(0xFF92400E),
        const Color(0xFFFEF3C7),
      ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  shipment.id,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    shipment.status.label,
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  shipment.formattedAmount,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              shipment.customerName,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: Colors.grey.shade600,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    shipment.destination,
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Driver: ${shipment.driverName} • ETA: ${shipment.etaMinutes == 0 ? 'Arrived' : '${shipment.etaMinutes} min'}',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: isUpdating ? null : onAdvanceStatus,
                  icon: isUpdating
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_alt, size: 18),
                  label: Text(
                    shipment.status == ShipmentStatus.delivered
                        ? 'Reset Status'
                        : 'Advance Status',
                  ),
                ),
                const SizedBox(width: 10),
                if (onPay != null)
                  FilledButton.tonalIcon(
                    onPressed: onPay,
                    icon: const Icon(Icons.payment, size: 18),
                    label: const Text('Checkout'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FailureView extends StatelessWidget {
  const _FailureView({
    required this.failure,
    required this.onRetry,
    required this.onResetHealthy,
  });

  final AppFailure failure;
  final VoidCallback onRetry;
  final VoidCallback onResetHealthy;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 48,
                  color: Colors.red.shade600,
                ),
                const SizedBox(height: 12),
                Text(
                  failure.code ?? 'API_FAILURE',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Colors.red.shade700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  failure.message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Mapped to ${failure.runtimeType} • Retryable: ${failure.isRetryable}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    if (failure.isRetryable)
                      FilledButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry Request'),
                      ),
                    OutlinedButton(
                      onPressed: onResetHealthy,
                      child: const Text('Switch to 200 OK'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
