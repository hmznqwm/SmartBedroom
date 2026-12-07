import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_sleep_app/ui/widgets/quick_device_controls.dart';

void main() {
  testWidgets('Kipas cycles Off, On, and Otomatis independently of the lamp', (
    tester,
  ) async {
    final commands = <String>[];

    Future<void> render({
      required bool fanOn,
      bool automatic = false,
      bool loading = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 300,
                child: QuickDeviceControls(
                  isLampOn: true,
                  isFanOn: fanOn,
                  isFanAutomatic: automatic,
                  isLoading: loading,
                  onSendCommand: commands.add,
                ),
              ),
            ),
          ),
        ),
      );
    }

    await render(fanOn: false);
    await tester.tap(find.text('Kipas Off'));
    await render(fanOn: true);
    await tester.tap(find.text('Kipas On'));
    await render(fanOn: true, automatic: true);
    expect(find.text('Sedang menyala'), findsOneWidget);
    await tester.tap(find.text('Kipas Otomatis'));
    await render(fanOn: false, automatic: true);
    expect(find.text('Sedang mati'), findsOneWidget);
    await tester.tap(find.text('Kipas Otomatis'));
    await tester.tap(find.text('Lampu Menyala'));
    await render(fanOn: false, loading: true);
    await tester.tap(find.text('Kipas Off'));

    expect(commands, ['/on', '/auto', '/off', '/off', '/lamp_off']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lamp and Fan buttons keep identical size across Off, On, and Otomatis', (
    tester,
  ) async {
    Future<void> pumpState({
      required bool fanOn,
      required bool automatic,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 340,
                child: QuickDeviceControls(
                  isLampOn: false,
                  isFanOn: fanOn,
                  isFanAutomatic: automatic,
                  isLoading: false,
                  onSendCommand: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pumpState(fanOn: false, automatic: false);
    final boxesOff = find.byType(AnimatedContainer);
    final lampOffSize = tester.getSize(boxesOff.at(0));
    final fanOffSize = tester.getSize(boxesOff.at(1));
    expect(fanOffSize, lampOffSize);

    await pumpState(fanOn: true, automatic: true);
    final boxesAuto = find.byType(AnimatedContainer);
    final lampAutoSize = tester.getSize(boxesAuto.at(0));
    final fanAutoSize = tester.getSize(boxesAuto.at(1));
    expect(fanAutoSize, lampAutoSize);
    expect(fanAutoSize.height, fanOffSize.height);
    expect(tester.takeException(), isNull);
  });
}
