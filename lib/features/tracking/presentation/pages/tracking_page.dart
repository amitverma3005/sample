import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/tracking_entities.dart';
import '../bloc/tracking_bloc.dart';
import '../widgets/route_map_canvas.dart';

class TrackingPage extends StatefulWidget {
  const TrackingPage({super.key});

  @override
  State<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends State<TrackingPage>
    with WidgetsBindingObserver {
  final TextEditingController _msgController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _msgController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final isBackground =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive;
    context.read<TrackingBloc>().add(
      TrackingBackgroundModeToggled(isBackground),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TrackingBloc, TrackingState>(
      builder: (context, state) {
        final bloc = context.read<TrackingBloc>();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _StatusSummaryCard(
              state: state,
              onToggleSocket: () {
                if (state.connectionStatus ==
                    SocketConnectionStatus.disconnected) {
                  bloc.add(const TrackingSocketConnectRequested());
                } else {
                  bloc.add(const TrackingSocketDisconnectRequested());
                }
              },
              onSimulateDrop: () =>
                  bloc.add(const TrackingSocketDropSimulated()),
              onSendPing: () => bloc.add(const TrackingPingRequested()),
              onToggleGps: () {
                if (state.isGpsActive) {
                  bloc.add(const TrackingGpsStopped());
                } else {
                  bloc.add(const TrackingGpsStarted());
                }
              },
              onToggleBackground: (val) =>
                  bloc.add(TrackingBackgroundModeToggled(val)),
            ),
            const SizedBox(height: 12),
            RouteMapCanvas(
              routePreview: state.routePreview,
              breadcrumbs: state.breadcrumbs,
              currentLocation: state.currentLocation,
              isBackgrounded: state.isBackgrounded,
            ),
            if (state.gpsError != null) ...[
              const SizedBox(height: 8),
              Text(
                'GPS Error: ${state.gpsError}',
                style: TextStyle(color: Colors.red.shade700, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgController,
                    decoration: InputDecoration(
                      hintText: 'Send WebSocket dispatch frame...',
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onSubmitted: (value) {
                      bloc.add(TrackingMessageSent(value));
                      _msgController.clear();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    bloc.add(TrackingMessageSent(_msgController.text));
                    _msgController.clear();
                  },
                  child: const Text('Send'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Real-Time WebSocket Frame Log',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Card(
              child: state.socketLogs.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No WebSocket frames recorded yet.'),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: state.socketLogs.length.clamp(0, 12),
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: Colors.grey.shade200),
                      itemBuilder: (context, index) {
                        final log = state.socketLogs[index];
                        final (icon, color) = switch (log.direction) {
                          SocketEventDirection.outgoing => (
                            Icons.north_east,
                            Colors.blue.shade700,
                          ),
                          SocketEventDirection.incoming => (
                            Icons.south_west,
                            Colors.green.shade700,
                          ),
                          SocketEventDirection.system => (
                            Icons.info_outline,
                            Colors.amber.shade800,
                          ),
                        };
                        return ListTile(
                          dense: true,
                          leading: Icon(icon, size: 18, color: color),
                          title: Text(
                            log.type,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: color,
                            ),
                          ),
                          subtitle: Text(
                            log.summary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Text(
                            '${log.timestamp.hour.toString().padLeft(2, '0')}:'
                            '${log.timestamp.minute.toString().padLeft(2, '0')}:'
                            '${log.timestamp.second.toString().padLeft(2, '0')}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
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

class _StatusSummaryCard extends StatelessWidget {
  const _StatusSummaryCard({
    required this.state,
    required this.onToggleSocket,
    required this.onSimulateDrop,
    required this.onSendPing,
    required this.onToggleGps,
    required this.onToggleBackground,
  });

  final TrackingState state;
  final VoidCallback onToggleSocket;
  final VoidCallback onSimulateDrop;
  final VoidCallback onSendPing;
  final VoidCallback onToggleGps;
  final ValueChanged<bool> onToggleBackground;

  @override
  Widget build(BuildContext context) {
    final socketColor = switch (state.connectionStatus) {
      SocketConnectionStatus.connected => Colors.green.shade700,
      SocketConnectionStatus.connecting ||
      SocketConnectionStatus.reconnecting => Colors.amber.shade800,
      SocketConnectionStatus.error => Colors.red.shade700,
      SocketConnectionStatus.disconnected => Colors.grey.shade700,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.circle, size: 10, color: socketColor),
                const SizedBox(width: 8),
                Text(
                  'WebSocket: ${state.connectionStatus.label}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: socketColor,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: state.bufferedCount > 0
                        ? Colors.amber.shade100
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'BG Queue: ${state.bufferedCount}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: onToggleSocket,
                  child: Text(
                    state.connectionStatus ==
                            SocketConnectionStatus.disconnected
                        ? 'Connect WS'
                        : 'Disconnect WS',
                  ),
                ),
                OutlinedButton(
                  onPressed:
                      state.connectionStatus == SocketConnectionStatus.connected
                      ? onSimulateDrop
                      : null,
                  child: const Text('Simulate Drop'),
                ),
                OutlinedButton(
                  onPressed:
                      state.connectionStatus == SocketConnectionStatus.connected
                      ? onSendPing
                      : null,
                  child: const Text('Ping'),
                ),
                FilledButton.tonal(
                  onPressed: onToggleGps,
                  child: Text(state.isGpsActive ? 'Stop GPS' : 'Start GPS'),
                ),
              ],
            ),
            const Divider(height: 20),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'Simulate Background State (Buffer & Batch Flush)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Pauses foreground socket emission, queues GPS locally, and flushes batch on resume.',
                style: TextStyle(fontSize: 11),
              ),
              value: state.isBackgrounded,
              onChanged: onToggleBackground,
            ),
          ],
        ),
      ),
    );
  }
}
