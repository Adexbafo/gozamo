import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('GoZaMo app renders matches navigation', (tester) async {
    await tester.pumpWidget(const GoZaMoApp());
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Matches'), findsWidgets);
  });
}
