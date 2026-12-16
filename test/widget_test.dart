import 'package:erd_betklm/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('شاشة البداية بتعرض اسم اللعبة', (tester) async {
    await tester.pumpWidget(const ErdBetklmApp());
    expect(find.text('القرد بيتكلم'), findsOneWidget);
  });
}
