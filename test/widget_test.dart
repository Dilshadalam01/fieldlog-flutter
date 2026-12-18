import 'package:fieldlog/app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('FieldLog opens on today’s empty visits page', (tester) async {
    await tester.pumpWidget(const FieldLogApp());

    expect(find.text('FieldLog'), findsOneWidget);
    expect(find.text("Today's visits"), findsOneWidget);
    expect(find.text('No visits logged today'), findsOneWidget);
  });
}
