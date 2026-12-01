import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/network/demo_backend/demo_backend.dart';
import '../core/network/dio_client.dart';
import '../core/theme/app_theme.dart';
import '../features/payments/data/gateways/payment_gateways.dart';
import '../features/payments/domain/entities/payment_entities.dart';
import '../features/payments/domain/repositories/payment_gateway.dart';
import '../features/payments/presentation/bloc/payment_bloc.dart';
import '../features/payments/presentation/bloc/payment_event.dart';
import '../features/payments/presentation/pages/payment_page.dart';
import '../features/shipments/data/datasources/shipment_remote_datasource.dart';
import '../features/shipments/data/repositories/shipment_repository_impl.dart';
import '../features/shipments/domain/repositories/shipment_repository.dart';
import '../features/shipments/domain/usecases/get_shipments_usecase.dart';
import '../features/shipments/domain/usecases/update_shipment_status_usecase.dart';
import '../features/shipments/presentation/bloc/shipments_bloc.dart';
import '../features/shipments/presentation/bloc/shipments_event.dart';
import '../features/shipments/presentation/pages/shipments_page.dart';
import '../features/tracking/data/datasources/location_datasource.dart';
import '../features/tracking/data/datasources/websocket_datasource.dart';
import '../features/tracking/data/repositories/tracking_repository_impl.dart';
import '../features/tracking/domain/repositories/tracking_repository.dart';
import '../features/tracking/presentation/bloc/tracking_bloc.dart';
import '../features/tracking/presentation/pages/tracking_page.dart';
import 'config/app_config.dart';
import 'widgets/config_dialog.dart';

class ArchitectureDemoApp extends StatelessWidget {
  const ArchitectureDemoApp({
    super.key,
    required this.demoBackend,
    this.shipmentRepositoryOverride,
    this.trackingRepositoryOverride,
    this.paymentGatewayOverride,
  });

  final DemoBackend demoBackend;
  final ShipmentRepository? shipmentRepositoryOverride;
  final TrackingRepository? trackingRepositoryOverride;
  final PaymentGateway? paymentGatewayOverride;

  @override
  Widget build(BuildContext context) {
    final config = AppConfig.instance;
    final dioClient = DioClient(config: config, demoBackend: demoBackend);

    final shipmentRepository =
        shipmentRepositoryOverride ??
        ShipmentRepositoryImpl(
          remoteDataSource: ShipmentRemoteDataSourceImpl(
            dioClient: dioClient,
            config: config,
          ),
        );

    final trackingRepository =
        trackingRepositoryOverride ??
        TrackingRepositoryImpl(
          locationDataSource: AdaptiveLocationDataSource(config: config),
          webSocketDataSource: WebSocketDataSource(
            config: config,
            demoBackend: demoBackend,
          ),
        );

    final paymentGateway =
        paymentGatewayOverride ??
        AdaptivePaymentGateway(
          config: config,
          demoGateway: DemoPaymentGateway(dioClient: dioClient, config: config),
          liveGateway: StripeApiPaymentGateway(
            dioClient: dioClient,
            config: config,
          ),
        );

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ShipmentRepository>.value(value: shipmentRepository),
        RepositoryProvider<TrackingRepository>.value(value: trackingRepository),
        RepositoryProvider<PaymentGateway>.value(value: paymentGateway),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => ShipmentsBloc(
              getShipments: GetShipmentsUseCase(shipmentRepository),
              updateShipmentStatus: UpdateShipmentStatusUseCase(
                shipmentRepository,
              ),
            )..add(const ShipmentsLoadRequested()),
          ),
          BlocProvider(
            create: (_) =>
                TrackingBloc(repository: trackingRepository)
                  ..add(const TrackingInitialized()),
          ),
          BlocProvider(create: (_) => PaymentBloc(gateway: paymentGateway)),
        ],
        child: MaterialApp(
          title: 'Flutter Clean Architecture Demo',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const _DemoHomeShell(),
        ),
      ),
    );
  }
}

class _DemoHomeShell extends StatefulWidget {
  const _DemoHomeShell();

  @override
  State<_DemoHomeShell> createState() => _DemoHomeShellState();
}

class _DemoHomeShellState extends State<_DemoHomeShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppConfig.instance,
      builder: (context, _) {
        final isDemo = AppConfig.instance.useDemoMode;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dispatch & Checkout Demo',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                Text(
                  isDemo
                      ? 'Zero-Key Simulator Mode (Local HTTP + WS)'
                      : 'Live Endpoint Mode',
                  style: TextStyle(
                    fontSize: 11,
                    color: isDemo
                        ? Colors.green.shade700
                        : Colors.blue.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: const Icon(Icons.vpn_key_outlined, size: 16),
                  label: const Text('Keys', style: TextStyle(fontSize: 12)),
                  onPressed: () => showCredentialsConfigDialog(context),
                ),
              ),
            ],
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              ShipmentsPage(
                onPayShipment: (shipment) {
                  setState(() => _tabIndex = 2);
                  context.read<PaymentBloc>().add(
                    PaymentCheckoutStarted(
                      amountCents: shipment.amountCents,
                      method: PaymentMethodType.stripeCard,
                      currency: shipment.currency.toLowerCase(),
                      orderLabel:
                          '${shipment.id} • ${shipment.customerName}',
                    ),
                  );
                },
              ),
              const TrackingPage(),
              const PaymentPage(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.local_shipping_outlined),
                selectedIcon: Icon(Icons.local_shipping),
                label: 'REST & BLoC',
              ),
              NavigationDestination(
                icon: Icon(Icons.gps_fixed_outlined),
                selectedIcon: Icon(Icons.gps_fixed),
                label: 'WS & GPS',
              ),
              NavigationDestination(
                icon: Icon(Icons.payments_outlined),
                selectedIcon: Icon(Icons.payments),
                label: 'Stripe / Apple Pay',
              ),
            ],
          ),
        );
      },
    );
  }
}
