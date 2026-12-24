import 'package:flutter_test/flutter_test.dart';
import 'package:hirewire/main.dart';

void main() {
  testWidgets('LoginScreen renders and toggles to register mode', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('REDLINE'), findsOneWidget);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);

    await tester.tap(find.text("Don't have an account? Register"));
    await tester.pump();

    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);
  });
}
