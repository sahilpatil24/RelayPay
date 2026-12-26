import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upi_mesh_app/core/theme/app_theme.dart';
import 'package:upi_mesh_app/presentation/providers/payment_provider.dart';
import 'package:upi_mesh_app/presentation/widgets/relay_components.dart';

void main() {
  testWidgets('DeliveryTrackerWidget renders Internet, SMS, and Mesh stages', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        home: const Scaffold(
          body: Column(
            children: [
              SimulatedMoneyBanner(),
              DeliveryTrackerWidget(
                stage: DeliveryStage.smsSentBleActive,
                smsSent: true,
                blePeersRelayed: 2,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.textContaining('Simulated Money'), findsOneWidget);
    expect(find.text('Internet'), findsOneWidget);
    expect(find.text('SMS Sent'), findsOneWidget);
    expect(find.text('Mesh (2)'), findsOneWidget);
  });
}
