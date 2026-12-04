import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/widgets/slide_to_confirm.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<int Function()> pump(WidgetTester tester) async {
    var confirmed = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: SlideToConfirm(
                label: 'Slide to connect', onConfirmed: () => confirmed++),
          ),
        ),
      ),
    ));
    return () => confirmed;
  }

  final knob = find.byKey(const ValueKey('slide_to_confirm_knob'));

  testWidgets('a tap or a short slide does not confirm', (tester) async {
    final confirmed = await pump(tester);
    await tester.tap(knob);
    await tester.drag(knob, const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(confirmed(), 0);
  });

  testWidgets('sliding all the way to the right confirms once',
      (tester) async {
    final confirmed = await pump(tester);
    await tester.drag(knob, const Offset(400, 0));
    await tester.pumpAndSettle();
    await tester.drag(knob, const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(confirmed(), 1);
  });
}
