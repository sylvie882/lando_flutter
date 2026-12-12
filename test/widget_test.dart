import 'package:flutter_test/flutter_test.dart';
import 'package:lando_hypermarket/main.dart';

void main() {
  testWidgets('Lando app displays customer navigation', (tester) async {
    await tester.pumpWidget(const LandoApp(enableRemoteData: false));
    expect(find.text('LANDO'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('Basket'), findsOneWidget);
  });
}
