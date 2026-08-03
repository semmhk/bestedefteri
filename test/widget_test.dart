import 'package:beste_defteri/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App renders home screen title', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: BesteDefteriApp(),
      ),
    );

    expect(find.text('Beste Defteri'), findsOneWidget);
  });
}
