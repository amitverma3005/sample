import 'package:flutter/material.dart';

import '../config/app_config.dart';

/// Shows how `AppConfig.configure(...)` injects optional live API keys,
/// while allowing zero-key Simulator Mode to work out of the box.
Future<void> showCredentialsConfigDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _CredentialsConfigDialog(),
  );
}

class _CredentialsConfigDialog extends StatefulWidget {
  const _CredentialsConfigDialog();

  @override
  State<_CredentialsConfigDialog> createState() =>
      _CredentialsConfigDialogState();
}

class _CredentialsConfigDialogState extends State<_CredentialsConfigDialog> {
  late final TextEditingController _restUrlCtrl;
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _wsUrlCtrl;
  late final TextEditingController _stripePkCtrl;
  late final TextEditingController _stripeBackendCtrl;
  late final TextEditingController _merchantIdCtrl;
  late bool _demoMode;
  late bool _simGps;

  @override
  void initState() {
    super.initState();
    final cfg = AppConfig.instance;
    _restUrlCtrl = TextEditingController(text: cfg.restBaseUrl);
    _apiKeyCtrl = TextEditingController(text: cfg.apiKey);
    _wsUrlCtrl = TextEditingController(text: cfg.socketUrl);
    _stripePkCtrl = TextEditingController(text: cfg.stripePublishableKey);
    _stripeBackendCtrl = TextEditingController(text: cfg.stripeBackendEndpoint);
    _merchantIdCtrl = TextEditingController(text: cfg.appleMerchantId);
    _demoMode = cfg.useDemoMode;
    _simGps = cfg.useSimulatedGps;
  }

  @override
  void dispose() {
    _restUrlCtrl.dispose();
    _apiKeyCtrl.dispose();
    _wsUrlCtrl.dispose();
    _stripePkCtrl.dispose();
    _stripeBackendCtrl.dispose();
    _merchantIdCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Keys & Simulator Mode'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Zero-Key Simulator Mode runs a real local HTTP + WebSocket server, simulated GPS route, and interactive Stripe/Apple Pay sheet without external keys.\n\nPass real keys below (or via AppConfig.configure(...)) to switch to live endpoints:',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Zero-Key Simulator Mode'),
                value: _demoMode,
                onChanged: (v) => setState(() => _demoMode = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Simulated GPS Route'),
                subtitle: const Text('Turn off to use device/GPX Geolocator'),
                value: _simGps,
                onChanged: (v) => setState(() => _simGps = v),
              ),
              const SizedBox(height: 8),
              _Field(controller: _restUrlCtrl, label: 'REST Base URL'),
              _Field(controller: _apiKeyCtrl, label: 'REST Bearer / API Key'),
              _Field(controller: _wsUrlCtrl, label: 'WebSocket URL (wss://)'),
              _Field(
                controller: _stripePkCtrl,
                label: 'Stripe Publishable Key (pk_test_...)',
              ),
              _Field(
                controller: _stripeBackendCtrl,
                label: 'Stripe PaymentIntent Backend URL',
              ),
              _Field(controller: _merchantIdCtrl, label: 'Apple Merchant ID'),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            AppConfig.resetToDemoMode();
            Navigator.of(context).pop();
          },
          child: const Text('Reset Demo'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            AppConfig.configure(
              restBaseUrl: _restUrlCtrl.text,
              apiKey: _apiKeyCtrl.text,
              socketUrl: _wsUrlCtrl.text,
              stripePublishableKey: _stripePkCtrl.text,
              stripeBackendEndpoint: _stripeBackendCtrl.text,
              appleMerchantId: _merchantIdCtrl.text,
              useDemoMode: _demoMode,
              useSimulatedGps: _simGps,
            );
            Navigator.of(context).pop();
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
