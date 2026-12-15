import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:furama_dining/motion.dart';

void main() {
  // Built below the screen (the list's cache), then brought in by a single jump of the scroll.
  testWidgets('what one scroll brings onto the screen comes in', (
    tester,
  ) async {
    final scroll = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: ListView(
          controller: scroll,
          children: const [
            SizedBox(height: 700),
            Reveal(child: SizedBox(height: 300, child: Text('below'))),
            SizedBox(height: 900),
          ],
        ),
      ),
    );
    double opacity() => tester
        .widget<FadeTransition>(
          find
              .ancestor(
                of: find.text('below', skipOffstage: false),
                matching: find.byType(FadeTransition, skipOffstage: false),
              )
              .first,
        )
        .opacity
        .value;

    await tester.pumpAndSettle();
    expect(opacity(), 0);
    scroll.jumpTo(400);
    await tester.pumpAndSettle();
    expect(opacity(), 1);
  });
}
