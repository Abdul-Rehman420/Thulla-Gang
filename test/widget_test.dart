import 'package:flutter_test/flutter_test.dart';
import 'package:thulla_master/main.dart';

void main() {
  testWidgets('ThullaMasterApp boots splash screen cleanly', (tester) async {
    await tester.pumpWidget(const ThullaMasterApp());
    expect(find.text('OFFLINE LAN MULTIPLAYER'), findsWidgets);
    await tester.pump(const Duration(seconds: 2));
  });
}
