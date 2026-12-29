import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_app/sdui.dart';

Widget _host(Map<String, dynamic> layout, String role) => MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (c) => Sdui.build(
            c,
            layout,
            SduiContext(vars: {'name': 'سارة'}, role: role, onAction: (_) {}),
          ),
        ),
      ),
    );

void main() {
  testWidgets('renders text with variables and hides role-restricted nodes', (tester) async {
    final layout = {
      'type': 'column',
      'children': [
        {'type': 'text', 'text': 'أهلاً {{name}}'},
        {'type': 'text', 'text': 'للمشرف فقط', 'visibleFor': ['admin']},
      ],
    };
    await tester.pumpWidget(_host(layout, 'student'));
    expect(find.text('أهلاً سارة'), findsOneWidget);
    expect(find.text('للمشرف فقط'), findsNothing);
  });

  testWidgets('unknown node types are ignored safely', (tester) async {
    await tester.pumpWidget(_host({'type': 'column', 'children': [{'type': 'script'}]}, 'student'));
    expect(tester.takeException(), isNull);
  });
}
