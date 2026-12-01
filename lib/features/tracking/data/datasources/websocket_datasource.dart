import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../../app/config/app_config.dart';
import '../../../../core/network/demo_backend/demo_backend.dart';
import '../../domain/entities/tracking_entities.dart';

/// Production-style WebSocket client with:
/// - Real [WebSocketChannel] connection to local [DemoBackend] or live URL
/// - Periodic heartbeat (`ping` -> `pong`)
/// - Bounded exponential backoff auto-reconnect (`1s -> 2s -> 4s -> 8s -> 16s`)
/// - Graceful web fallback when `dart:io` loopback is unavailable on Chrome
class WebSocketDataSource {
  WebSocketDataSource({
    required this._config,
    required this._demoBackend,
  });

  final AppConfig _config;
  final DemoBackend _demoBackend;

  final _statusController =
      StreamController<SocketConnectionStatus>.broadcast();
  final _eventController = StreamController<SocketEvent>.broadcast();

  Stream<SocketConnectionStatus> get statusStream => _statusController.stream;
  Stream<SocketEvent> get eventStream => _eventController.stream;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _channelSub;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  bool _manualDisconnect = false;
  int _reconnectAttempt = 0;

  String get effectiveSocketUrl =>
      _config.useDemoMode || _config.socketUrl.isEmpty
      ? _demoBackend.webSocketUrl
      : _config.socketUrl;

  Future<void> connect() async {
    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    await _teardownChannel();

    _emitStatus(SocketConnectionStatus.connecting);
    final url = effectiveSocketUrl;
    _emitSystem('DIAL', 'Connecting to $url');

    if (kIsWeb && _config.useDemoMode) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      _reconnectAttempt = 0;
      _emitStatus(SocketConnectionStatus.connected);
      _emitIncoming('server.welcome', 'Connected to Web Simulator Socket');
      _startHeartbeat();
      return;
    }

    try {
      final uri = Uri.parse(url);
      final channel = WebSocketChannel.connect(uri);
      await channel.ready;

      _channel = channel;
      _reconnectAttempt = 0;
      _emitStatus(SocketConnectionStatus.connected);
      _startHeartbeat();

      _channelSub = channel.stream.listen(
        _handleIncomingFrame,
        onError: (Object error) {
          _emitSystem('SOCKET_ERROR', error.toString());
          _scheduleReconnect();
        },
        onDone: () {
          if (!_manualDisconnect) {
            _emitSystem('SOCKET_CLOSED', 'Connection closed unexpectedly');
            _scheduleReconnect();
          }
        },
      );
    } catch (error) {
      _emitSystem('CONNECT_FAILED', error.toString());
      _scheduleReconnect();
    }
  }

  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    await _teardownChannel();
    _emitStatus(SocketConnectionStatus.disconnected);
    _emitSystem('DISCONNECT', 'Closed by client');
  }

  Future<void> simulateUnexpectedDrop() async {
    if (_manualDisconnect) return;
    _emitSystem('FAULT_INJECT', 'Simulating unexpected TCP/WebSocket drop...');
    await _teardownChannel();
    _scheduleReconnect();
  }

  void sendJson(Map<String, dynamic> payload) {
    final type = (payload['type'] as String?) ?? 'message';
    final encoded = jsonEncode(payload);

    if (kIsWeb && _config.useDemoMode) {
      _emitOutgoing(type, encoded);
      if (type == 'ping') {
        _emitIncoming('pong', 'Web simulator heartbeat ack');
      } else if (type == 'location.batch') {
        final count = (payload['points'] as List<dynamic>? ?? const []).length;
        _emitIncoming('location.batch_ack', 'Flushed $count buffered points');
      } else {
        _emitIncoming('ack', 'Processed $type');
      }
      return;
    }

    final channel = _channel;
    if (channel == null) {
      _emitSystem('DROP_OUTBOUND', 'Cannot send $type while disconnected');
      return;
    }

    channel.sink.add(encoded);
    _emitOutgoing(type, _summarizePayload(payload));
  }

  void _handleIncomingFrame(dynamic raw) {
    if (raw is! String) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final type = (decoded['type'] as String?) ?? 'frame';
      final summary =
          (decoded['note'] as String?) ??
          (decoded['message'] as String?) ??
          raw;
      _emitIncoming(type, summary);
    } catch (_) {
      _emitIncoming('raw', raw);
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      sendJson({
        'type': 'ping',
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }

  void _scheduleReconnect() {
    if (_manualDisconnect) return;
    _heartbeatTimer?.cancel();
    _reconnectAttempt++;
    final delaySec = math.min(16, math.pow(2, _reconnectAttempt - 1).toInt());
    _emitStatus(SocketConnectionStatus.reconnecting);
    _emitSystem(
      'BACKOFF',
      'Reconnect attempt #$_reconnectAttempt scheduled in ${delaySec}s',
    );
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySec), () {
      if (!_manualDisconnect) {
        unawaited(connect());
      }
    });
  }

  Future<void> _teardownChannel() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    await _channelSub?.cancel();
    _channelSub = null;
    await _channel?.sink.close();
    _channel = null;
  }

  String _summarizePayload(Map<String, dynamic> payload) {
    final type = payload['type'];
    if (type == 'location.update' && payload['payload'] is Map) {
      final p = payload['payload'] as Map;
      return 'seq=${p['seq']} (${p['lat']}, ${p['lng']})';
    }
    if (type == 'location.batch' && payload['points'] is List) {
      return 'Flushing ${(payload['points'] as List).length} buffered GPS points';
    }
    return jsonEncode(payload);
  }

  void _emitStatus(SocketConnectionStatus status) {
    if (!_statusController.isClosed) _statusController.add(status);
  }

  void _emitIncoming(String type, String summary) {
    if (!_eventController.isClosed) {
      _eventController.add(
        SocketEvent(
          direction: SocketEventDirection.incoming,
          type: type,
          summary: summary,
          timestamp: DateTime.now(),
        ),
      );
    }
  }

  void _emitOutgoing(String type, String summary) {
    if (!_eventController.isClosed) {
      _eventController.add(
        SocketEvent(
          direction: SocketEventDirection.outgoing,
          type: type,
          summary: summary,
          timestamp: DateTime.now(),
        ),
      );
    }
  }

  void _emitSystem(String type, String summary) {
    if (!_eventController.isClosed) {
      _eventController.add(
        SocketEvent(
          direction: SocketEventDirection.system,
          type: type,
          summary: summary,
          timestamp: DateTime.now(),
        ),
      );
    }
  }

  Future<void> dispose() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    await _teardownChannel();
    await _statusController.close();
    await _eventController.close();
  }
}
