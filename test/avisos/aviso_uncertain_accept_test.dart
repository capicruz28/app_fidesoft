import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/auth/auth_failure.dart';
import 'package:app_fidesoft/core/network/uncertain_operation.dart';
import 'package:app_fidesoft/core/theme/app_colors.dart';
import 'package:app_fidesoft/data/models/aviso_pendiente_model.dart';
import 'package:app_fidesoft/data/services/avisos_service.dart';
import 'package:app_fidesoft/features/avisos/presentation/aviso_pendiente_screen.dart';

class _FakeAvisos extends AvisosService {
  _FakeAvisos({
    this.acceptError,
    this.pendienteAfter,
  });

  Object? acceptError;
  AvisoPendienteResponse? pendienteAfter;
  int acceptCalls = 0;
  int pendienteCalls = 0;

  @override
  Future<Map<String, dynamic>> marcarVisualizado() async => {'ok': true};

  @override
  Future<Map<String, dynamic>> aceptarConforme() async {
    acceptCalls++;
    if (acceptError != null) throw acceptError!;
    return {'ok': true};
  }

  @override
  Future<AvisoPendienteResponse> obtenerAvisoPendiente() async {
    pendienteCalls++;
    return pendienteAfter ??
        AvisoPendienteResponse(pendiente: true, aviso: null);
  }
}

void main() {
  final aviso = AvisoPendiente(
    ctraba: 'T1',
    saprob: 'P',
    faprob: null,
    fvisual: null,
    archivoPdfBase64: 'JVBERi0xLjQ=',
    nombreArchivo: 'a.pdf',
  );

  testWidgets('timeout + pendiente false → confirma sin 2º POST',
      (tester) async {
    final service = _FakeAvisos(
      acceptError: AuthException.network(
        't',
        code: AuthException.timeoutCode,
      ),
      pendienteAfter: AvisoPendienteResponse(pendiente: false, aviso: null),
    );
    bool? popped;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              popped = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => AvisoPendienteScreen(
                    aviso: aviso,
                    primaryColor: AppColors.primary,
                    avisosService: service,
                    presentPdfForTest: (_, __, ___) async {},
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('checkbox_conforme')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_grabar')));
    await tester.pumpAndSettle();

    expect(service.acceptCalls, 1);
    expect(service.pendienteCalls, greaterThanOrEqualTo(1));
    expect(popped, isTrue);
    expect(find.textContaining(uncertainOperationMessage), findsNothing);
  });

  testWidgets('timeout + sigue pendiente → diálogo; sin 2º POST',
      (tester) async {
    final service = _FakeAvisos(
      acceptError: AuthException.network('socket'),
      pendienteAfter: AvisoPendienteResponse(pendiente: true, aviso: aviso),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AvisoPendienteScreen(
          aviso: aviso,
          primaryColor: AppColors.primary,
          avisosService: service,
          presentPdfForTest: (_, __, ___) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('checkbox_conforme')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_grabar')));
    await tester.pumpAndSettle();

    expect(find.textContaining(uncertainOperationMessage), findsOneWidget);
    expect(service.acceptCalls, 1);
    await tester.tap(find.byKey(const Key('uncertain_primary')));
    await tester.pumpAndSettle();
    expect(service.acceptCalls, 1);
  });
}
