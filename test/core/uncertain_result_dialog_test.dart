import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/network/uncertain_operation.dart';
import 'package:app_fidesoft/core/widgets/uncertain_result_dialog.dart';

void main() {
  testWidgets('muestra mensaje canónico y acciones', (tester) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await showUncertainResultDialog(
                context,
                secondaryLabel: 'Verificar',
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining(uncertainOperationMessage), findsOneWidget);
    expect(find.textContaining('pudo haberse registrado'), findsOneWidget);

    await tester.tap(find.byKey(const Key('uncertain_secondary')));
    await tester.pumpAndSettle();
    expect(result, 'secondary');
  });
}
