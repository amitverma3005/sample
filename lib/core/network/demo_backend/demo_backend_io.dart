import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'demo_backend.dart';

DemoBackend createPlatformDemoBackend() => _IoDemoBackend();

class _IoDemoBackend implements DemoBackend {
  HttpServer? _server;
  final Set<WebSocket> _activeSockets = <WebSocket>{};
  int _paymentSequence = 1000;

  final List<Map<String, dynamic>> _shipments = [
    {
      'id': 'SHP-4091',
      'customerName': 'Acme Medical Supply',
      'destination': '742 Evergreen Terrace, San Francisco, CA',
      'status': 'in_transit',
      'etaMinutes': 14,
      'amountCents': 4990,
      'currency': 'USD',
      'driverName': 'Elena Rostova',
      'updatedAt': DateTime.now()
          .subtract(const Duration(minutes: 4))
          .toUtc()
          .toIso8601String(),
    },
    {
      'id': 'SHP-4092',
      'customerName': 'Northstar Roasters',
      'destination': '215 Market St, Suite 400, San Francisco, CA',
      'status': 'pending_pickup',
      'etaMinutes': 32,
      'amountCents': 2450,
      'currency': 'USD',
      'driverName': 'Marcus Vance',
      'updatedAt': DateTime.now()
          .subtract(const Duration(minutes: 12))
          .toUtc()
          .toIso8601String(),
    },
    {
      'id': 'SHP-4093',
      'customerName': 'Bayview Robotics Lab',
      'destination': '1600 Owens St, Mission Bay, CA',
      'status': 'delivered',
      'etaMinutes': 0,
      'amountCents': 8900,
      'currency': 'USD',
      'driverName': 'Priya Nair',
      'updatedAt': DateTime.now()
          .subtract(const Duration(minutes: 38))
          .toUtc()
          .toIso8601String(),
    },
    {
      'id': 'SHP-4094',
      'customerName': 'Harbor Cold Chain',
      'destination': 'Pier 27 Terminal, Embarcadero, CA',
      'status': 'delayed',
      'etaMinutes': 47,
      'amountCents': 12500,
      'currency': 'USD',
      'driverName': 'David Kim',
      'updatedAt': DateTime.now()
          .subtract(const Duration(minutes: 2))
          .toUtc()
          .toIso8601String(),
    },
  ];

  @override
  bool get isRunning => _server != null;

  @override
  String get restBaseUrl {
    final port = _server?.port ?? 0;
    return 'http://127.0.0.1:$port/api/v1';
  }

  @override
  String get webSocketUrl {
    final port = _server?.port ?? 0;
    return 'ws://127.0.0.1:$port/ws/tracking';
  }

  @override
  Future<void> start() async {
    if (_server != null) return;
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server!.listen(_handleRequest);
  }

  @override
  Future<void> stop() async {
    for (final socket in _activeSockets.toList()) {
      await socket.close();
    }
    _activeSockets.clear();
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final path = request.uri.path;

    if (path == '/ws/tracking' &&
        WebSocketTransformer.isUpgradeRequest(request)) {
      await _handleWebSocket(request);
      return;
    }

    // Optional fault injection to demonstrate BLoC + Dio error handling live.
    final fault =
        request.uri.queryParameters['fault'] ??
        request.headers.value('x-simulate-fault');
    if (fault != null && fault.isNotEmpty) {
      await _handleSimulatedFault(request, fault);
      return;
    }

    if (path == '/api/v1/shipments' && request.method == 'GET') {
      await Future<void>.delayed(const Duration(milliseconds: 280));
      await _sendJson(request.response, HttpStatus.ok, {
        'data': _shipments,
        'meta': {
          'count': _shipments.length,
          'source': 'local_loopback_http_server',
        },
      });
      return;
    }

    if (path.startsWith('/api/v1/shipments/') && request.method == 'PATCH') {
      final id = path.replaceFirst('/api/v1/shipments/', '');
      final body = await utf8.decoder.bind(request).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final index = _shipments.indexWhere((s) => s['id'] == id);
      if (index == -1) {
        await _sendJson(request.response, HttpStatus.notFound, {
          'error': {'code': 'SHIPMENT_NOT_FOUND', 'message': 'No shipment $id'},
        });
        return;
      }

      final updated = Map<String, dynamic>.from(_shipments[index]);
      if (decoded['status'] != null) {
        updated['status'] = decoded['status'];
      }
      if (decoded['etaMinutes'] != null) {
        updated['etaMinutes'] = decoded['etaMinutes'];
      }
      updated['updatedAt'] = DateTime.now().toUtc().toIso8601String();
      _shipments[index] = updated;

      await _sendJson(request.response, HttpStatus.ok, {'data': updated});
      return;
    }

    if (path == '/api/v1/payments/intents' && request.method == 'POST') {
      final body = await utf8.decoder.bind(request).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      await Future<void>.delayed(const Duration(milliseconds: 350));

      _paymentSequence++;
      final intentId = 'pi_demo_$_paymentSequence';
      final clientSecret = '${intentId}_secret_${DateTime.now().millisecondsSinceEpoch}';
      await _sendJson(request.response, HttpStatus.created, {
        'id': intentId,
        'client_secret': clientSecret,
        'amount': decoded['amount'] ?? 4990,
        'currency': decoded['currency'] ?? 'usd',
        'status': 'requires_payment_method',
        'payment_method_types': ['card', 'apple_pay'],
      });
      return;
    }

    if (path.startsWith('/api/v1/payments/intents/') &&
        path.endsWith('/confirm') &&
        request.method == 'POST') {
      final intentId = path
          .replaceFirst('/api/v1/payments/intents/', '')
          .replaceFirst('/confirm', '');
      final body = await utf8.decoder.bind(request).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final scenario = (decoded['scenario'] as String?) ?? 'success';
      await Future<void>.delayed(const Duration(milliseconds: 420));

      switch (scenario) {
        case 'requires_action':
          await _sendJson(request.response, HttpStatus.ok, {
            'id': intentId,
            'status': 'requires_action',
            'next_action': {
              'type': 'use_stripe_sdk',
              'challenge_url': 'https://hooks.stripe.com/3d_secure_2/demo',
            },
          });
          return;
        case 'card_declined':
          await _sendJson(request.response, HttpStatus.paymentRequired, {
            'error': {
              'code': 'card_declined',
              'decline_code': 'generic_decline',
              'message': 'Your card was declined by the issuing bank.',
            },
          });
          return;
        case 'insufficient_funds':
          await _sendJson(request.response, HttpStatus.paymentRequired, {
            'error': {
              'code': 'card_declined',
              'decline_code': 'insufficient_funds',
              'message': 'Your card has insufficient funds.',
            },
          });
          return;
        case 'network_error':
          await _sendJson(request.response, HttpStatus.serviceUnavailable, {
            'error': {
              'code': 'gateway_timeout',
              'message': 'Payment processor temporarily unreachable.',
            },
          });
          return;
        default:
          await _sendJson(request.response, HttpStatus.ok, {
            'id': intentId,
            'status': 'succeeded',
            'charge_id': 'ch_demo_$_paymentSequence',
            'amount_received': decoded['amount'] ?? 4990,
            'currency': decoded['currency'] ?? 'usd',
            'payment_method_details': {
              'type': decoded['method'] ?? 'card',
              'last4': decoded['last4'] ?? '4242',
              'brand': decoded['brand'] ?? 'visa',
            },
          });
          return;
      }
    }

    await _sendJson(request.response, HttpStatus.notFound, {
      'error': {'code': 'NOT_FOUND', 'message': 'Route $path not found'},
    });
  }

  Future<void> _handleSimulatedFault(HttpRequest request, String fault) async {
    switch (fault) {
      case 'timeout':
        // Hold connection longer than Dio receiveTimeout so Dio throws Timeout.
        await Future<void>.delayed(const Duration(seconds: 6));
        if (!request.response.headers.chunkedTransferEncoding) {
          try {
            await _sendJson(request.response, HttpStatus.gatewayTimeout, {
              'error': {'code': 'TIMEOUT', 'message': 'Simulated timeout'},
            });
          } catch (_) {
            // Client already closed connection on timeout.
          }
        }
        return;
      case '401':
        await _sendJson(request.response, HttpStatus.unauthorized, {
          'error': {
            'code': 'UNAUTHORIZED',
            'message': 'Simulated 401: Bearer token expired or missing.',
          },
        });
        return;
      case '404':
        await _sendJson(request.response, HttpStatus.notFound, {
          'error': {
            'code': 'NOT_FOUND',
            'message': 'Simulated 404: Resource endpoint not found.',
          },
        });
        return;
      case '503':
        await _sendJson(request.response, HttpStatus.serviceUnavailable, {
          'error': {
            'code': 'SERVICE_UNAVAILABLE',
            'message': 'Simulated 503: Upstream dispatch cluster overloaded.',
          },
        });
        return;
      case 'malformed':
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.json;
        request.response.write('{"data": "unexpected_non_list_payload"}');
        await request.response.close();
        return;
      default:
        await _sendJson(request.response, HttpStatus.badRequest, {
          'error': {'code': 'BAD_REQUEST', 'message': 'Unknown fault $fault'},
        });
    }
  }

  Future<void> _handleWebSocket(HttpRequest request) async {
    final socket = await WebSocketTransformer.upgrade(request);
    _activeSockets.add(socket);

    socket.add(
      jsonEncode({
        'type': 'server.welcome',
        'message': 'Connected to local WebSocket telemetry broker',
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      }),
    );

    socket.listen(
      (dynamic raw) {
        if (raw is! String) return;
        try {
          final decoded = jsonDecode(raw) as Map<String, dynamic>;
          final type = decoded['type'] as String? ?? 'unknown';

          if (type == 'ping') {
            socket.add(
              jsonEncode({
                'type': 'pong',
                'timestamp': DateTime.now().toUtc().toIso8601String(),
              }),
            );
            return;
          }

          if (type == 'location.update') {
            final payload = decoded['payload'] as Map<String, dynamic>? ?? {};
            socket.add(
              jsonEncode({
                'type': 'location.ack',
                'seq': payload['seq'],
                'receivedAt': DateTime.now().toUtc().toIso8601String(),
                'note': 'Telemetry persisted to dispatch stream',
              }),
            );
            return;
          }

          if (type == 'location.batch') {
            final points = decoded['points'] as List<dynamic>? ?? const [];
            socket.add(
              jsonEncode({
                'type': 'location.batch_ack',
                'count': points.length,
                'receivedAt': DateTime.now().toUtc().toIso8601String(),
                'note': 'Flushed ${points.length} buffered background points',
              }),
            );
            return;
          }

          socket.add(
            jsonEncode({
              'type': 'dispatch.echo',
              'payload': decoded,
              'timestamp': DateTime.now().toUtc().toIso8601String(),
            }),
          );
        } catch (_) {
          socket.add(
            jsonEncode({
              'type': 'server.error',
              'message': 'Invalid JSON frame',
            }),
          );
        }
      },
      onDone: () => _activeSockets.remove(socket),
      onError: (_) => _activeSockets.remove(socket),
      cancelOnError: true,
    );
  }

  Future<void> _sendJson(
    HttpResponse response,
    int statusCode,
    Map<String, dynamic> body,
  ) async {
    response.statusCode = statusCode;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }
}
