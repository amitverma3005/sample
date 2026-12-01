# Flutter Clean Architecture, Real-Time & Payments Demo

A self-contained, simulator-ready Flutter demonstration project showcasing:

1. **BLoC + Clean Architecture + REST API + Error Handling** (`lib/features/shipments`)
2. **Real-Time WebSocket Communication + Background GPS Tracking** (`lib/features/tracking`)
3. **Stripe & Apple Pay Payment-State Handling** (`lib/features/payments`)

---

## Zero-Key Simulator Mode (Works Out of the Box)

No API keys, backend deployment, or paid accounts are required to run and verify every feature in iOS Simulator or Android Emulator:

- **Embedded Local HTTP & WebSocket Server (`DemoBackend`)**: On IO platforms, `dart:io` `HttpServer` + `WebSocketTransformer` binds on `127.0.0.1:<ephemeral_port>` at launch, so `Dio` and `WebSocketChannel` execute real TCP/HTTP/WebSocket round-trips locally.
- **Zero-Key Map Canvas (`RouteMapCanvas`)**: Renders live GPS coordinates, planned route, traveled polyline, background-buffered breadcrumbs, speed, and heading via `CustomPainter` without requiring a Google Maps API key.
- **Interactive Stripe & Apple Pay Simulator (`SimulatedPaymentSheet`)**: Simulates `PaymentIntent` creation, idempotency keys, PaymentSheet / Apple Pay confirmation, 3D Secure (SCA) challenges, card declines (`402`), insufficient funds, gateway timeouts (`503`), and clean user cancellation.

### Passing Real Keys (`AppConfig.configure`)

All keys and endpoints are centralized in [`AppConfig.configure(...)`](lib/app/config/app_config.dart). You can either pass them in `lib/main.dart` or via the in-app **Keys** button in the top bar:

```dart
AppConfig.configure(
  restBaseUrl: 'https://api.yourdomain.com/v1',
  apiKey: 'Bearer your_token',
  socketUrl: 'wss://ws.yourdomain.com/tracking',
  stripePublishableKey: 'pk_test_...',
  stripeBackendEndpoint: 'https://api.yourdomain.com/v1/payments/intents',
  appleMerchantId: 'merchant.com.yourdomain.app',
  useDemoMode: false,
  useSimulatedGps: false,
);
```

---

## Architecture Overview

```text
lib/
├── app/
│   ├── app.dart                        # Repository & BLoC wiring
│   ├── config/app_config.dart          # Single AppConfig.configure(...) entry point
│   └── widgets/config_dialog.dart      # Runtime Keys & Mode switcher
├── core/
│   ├── error/
│   │   ├── app_failure.dart            # Sealed AppFailure hierarchy
│   │   └── result.dart                 # Sealed Result<T> (Success | Err)
│   └── network/
│       ├── dio_client.dart             # Retry, auth interceptor & DioException -> AppFailure mapping
│       └── demo_backend/               # Local loopback HTTP + WebSocket server
└── features/
    ├── shipments/                      # Clean Architecture: domain / data / presentation (BLoC)
    ├── tracking/                       # WebSocket reconnect/heartbeat + GPS background buffering
    └── payments/                       # Stripe & Apple Pay payment-state machine + audit trail
```

---

## Feature Walkthroughs

### 1. REST & BLoC (`ShipmentsBloc`)
- **Layers**: `Shipment` entity & `ShipmentRepository` interface (`domain`) -> `ShipmentDto` & `ShipmentRemoteDataSourceImpl` (`data`) -> `ShipmentsBloc` (`presentation`).
- **Error Handling**: Tap any fault chip (`Healthy 200 OK`, `Timeout (3s)`, `401 Unauthorized`, `404 Not Found`, `503 Server Error`, `Malformed JSON`) to verify `DioClient` retry behavior, typed `AppFailure` mapping, and `ShipmentsBloc` recovery states.

### 2. WebSocket & Background GPS (`TrackingBloc`)
- **WebSocket**: Real `WebSocketChannel` with periodic `ping`/`pong` heartbeat and bounded exponential backoff auto-reconnect (`1s -> 2s -> 4s -> 8s -> 16s`). Tap **Simulate Drop** to observe automatic recovery.
- **Background GPS**: Platform permissions & background modes configured in `ios/Runner/Info.plist` and `android/app/src/main/AndroidManifest.xml`, backed by `DeviceGeolocatorDataSource` (`package:geolocator`) and `SimulatedGpsRouteDataSource`. Toggling **Simulate Background State** (or backgrounding the app via `WidgetsBindingObserver`) queues GPS points locally and flushes a `location.batch` frame on resume.

### 3. Stripe & Apple Pay State Machine (`PaymentBloc`)
- **Lifecycle**: `idle` -> `creatingIntent` -> `awaitingConfirmation` -> `confirming` -> (`requires3dsAction` -> `confirming`) -> `succeeded` | `cancelled` | `failed`.
- **Audit Trail**: Every transition, `Idempotency-Key`, and `PaymentIntent` ID is logged in real time on screen.

---

## Running & Testing

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```
