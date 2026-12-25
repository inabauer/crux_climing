import 'package:flutter_test/flutter_test.dart';
import 'package:crux/main.dart';

void main() {
  testWidgets('CRUX app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const CruxApp());

    expect(find.text('CRUX'), findsWidgets);
  });
}
