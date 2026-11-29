import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_fidesoft/core/theme/app_theme.dart';
import 'package:app_fidesoft/core/widgets/app_button.dart';
import 'package:app_fidesoft/data/services/auth_service.dart';
import 'package:app_fidesoft/features/auth/presentation/cambiar_contrasena_screen.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({
    this.error,
    this.delayed,
  });

  Object? error;
  Completer<Map<String, dynamic>>? delayed;
  int callCount = 0;
  String? lastActual;
  String? lastNueva;
  final List<Map<String, String>> payloads = [];

  @override
  Future<Map<String, dynamic>> cambiarContrasena({
    required String contrasenaActual,
    required String nuevaContrasena,
  }) async {
    callCount++;
    lastActual = contrasenaActual;
    lastNueva = nuevaContrasena;
    payloads.add({
      'contrasena_actual': contrasenaActual,
      'nueva_contrasena': nuevaContrasena,
    });
    if (delayed != null) {
      return delayed!.future;
    }
    if (error != null) {
      throw error!;
    }
    return const {'ok': true};
  }
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required AuthService auth,
  ThemeMode mode = ThemeMode.light,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: CambiarContrasenaScreen(authService: auth),
    ),
  );
  await tester.pump();
}

Future<void> _fillValidForm(
  WidgetTester tester, {
  String actual = 'OldPass1',
  String nueva = 'NewPass1',
  String confirmar = 'NewPass1',
}) async {
  await tester.enterText(
    find.byKey(const Key('field_contrasena_actual')),
    actual,
  );
  await tester.enterText(
    find.byKey(const Key('field_nueva_contrasena')),
    nueva,
  );
  await tester.enterText(
    find.byKey(const Key('field_confirmar_contrasena')),
    confirmar,
  );
  await tester.pump();
}

Future<void> _tapGuardar(WidgetTester tester) async {
  final btn = find.byKey(const Key('btn_guardar_cambios'));
  await tester.dragUntilVisible(
    btn,
    find.byType(SingleChildScrollView),
    const Offset(0, -120),
  );
  await tester.pump();
  await tester.tap(btn);
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CambiarContrasenaScreen', () {
    testWidgets('renderizado inicial', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      expect(find.text('Cambiar contraseña'), findsOneWidget);
      expect(find.text('Actualiza tu clave de acceso'), findsOneWidget);
      expect(find.text('Contraseña actual'), findsOneWidget);
      expect(find.text('Nueva contraseña'), findsOneWidget);
      expect(find.text('Confirmar nueva contraseña'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsOneWidget);
      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
      expect(find.text('Al menos una letra mayúscula'), findsOneWidget);
      expect(find.text('Al menos una letra minúscula'), findsOneWidget);
      expect(find.text('Al menos un número'), findsOneWidget);
      expect(
        find.text('Debe ser diferente a la contraseña actual.'),
        findsOneWidget,
      );
    });

    testWidgets('contraseña actual obligatoria', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      await _tapGuardar(tester);

      expect(find.text('Ingresa tu contraseña actual'), findsOneWidget);
      expect(auth.callCount, 0);
    });

    testWidgets('nueva contraseña obligatoria', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      await tester.enterText(
        find.byKey(const Key('field_contrasena_actual')),
        'OldPass1',
      );
      await _tapGuardar(tester);

      expect(find.text('Este campo es obligatorio'), findsOneWidget);
      expect(auth.callCount, 0);
    });

    testWidgets('longitud mínima', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      await _fillValidForm(tester, nueva: 'Ab1', confirmar: 'Ab1');
      await _tapGuardar(tester);

      expect(
        find.text('La contraseña debe tener al menos 8 caracteres'),
        findsOneWidget,
      );
      expect(auth.callCount, 0);
    });

    testWidgets('requiere mayúscula', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      await _fillValidForm(tester, nueva: 'newpass1', confirmar: 'newpass1');
      await _tapGuardar(tester);

      expect(
        find.text('La contraseña debe contener al menos una mayúscula'),
        findsOneWidget,
      );
      expect(auth.callCount, 0);
    });

    testWidgets('requiere minúscula', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      await _fillValidForm(tester, nueva: 'NEWPASS1', confirmar: 'NEWPASS1');
      await _tapGuardar(tester);

      expect(
        find.text('La contraseña debe contener al menos una minúscula'),
        findsOneWidget,
      );
      expect(auth.callCount, 0);
    });

    testWidgets('requiere número', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      await _fillValidForm(tester, nueva: 'NewPassword', confirmar: 'NewPassword');
      await _tapGuardar(tester);

      expect(
        find.text('La contraseña debe contener al menos un número'),
        findsOneWidget,
      );
      expect(auth.callCount, 0);
    });

    testWidgets('confirmación obligatoria', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      await tester.enterText(
        find.byKey(const Key('field_contrasena_actual')),
        'OldPass1',
      );
      await tester.enterText(
        find.byKey(const Key('field_nueva_contrasena')),
        'NewPass1',
      );
      await _tapGuardar(tester);

      expect(find.text('Confirma tu nueva contraseña'), findsOneWidget);
      expect(auth.callCount, 0);
    });

    testWidgets('confirmación diferente', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      await _fillValidForm(tester, confirmar: 'OtherPass1');
      expect(find.text('Las contraseñas no coinciden'), findsWidgets);

      await _tapGuardar(tester);

      expect(auth.callCount, 0);
    });

    testWidgets('confirmación coincidente muestra indicador', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      await _fillValidForm(tester);
      expect(find.text('Las contraseñas coinciden'), findsOneWidget);
    });

    bool isObscured(WidgetTester tester, Key fieldKey) {
      final editable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(fieldKey),
          matching: find.byType(EditableText),
        ),
      );
      return editable.obscureText;
    }

    testWidgets('visibilidad independiente de los tres campos', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);

      expect(
        isObscured(tester, const Key('field_contrasena_actual')),
        isTrue,
      );

      await tester.tap(find.byKey(const Key('toggle_contrasena_actual')));
      await tester.pump();

      expect(
        isObscured(tester, const Key('field_contrasena_actual')),
        isFalse,
      );
      expect(
        isObscured(tester, const Key('field_nueva_contrasena')),
        isTrue,
      );
      expect(
        isObscured(tester, const Key('field_confirmar_contrasena')),
        isTrue,
      );

      await tester.tap(find.byKey(const Key('toggle_nueva_contrasena')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('toggle_confirmar_contrasena')));
      await tester.pump();

      expect(
        isObscured(tester, const Key('field_nueva_contrasena')),
        isFalse,
      );
      expect(
        isObscured(tester, const Key('field_confirmar_contrasena')),
        isFalse,
      );
    });

    testWidgets('botón deshabilitado durante loading y evita doble envío',
        (tester) async {
      final delayed = Completer<Map<String, dynamic>>();
      final auth = _FakeAuthService(delayed: delayed);
      await _pumpScreen(tester, auth: auth);
      await _fillValidForm(tester);

      await _tapGuardar(tester);

      expect(auth.callCount, 1);
      final button = tester.widget<AppButton>(
        find.byKey(const Key('btn_guardar_cambios')),
      );
      expect(button.isLoading, isTrue);
      expect(button.onPressed, isNull);

      await tester.tap(
        find.byKey(const Key('btn_guardar_cambios')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(auth.callCount, 1);

      delayed.complete(const {'ok': true});
      await tester.pumpAndSettle();
    });

    testWidgets('payload exacto sin confirmación y pop(true)', (tester) async {
      final auth = _FakeAuthService();
      Object? popped;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    popped = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            CambiarContrasenaScreen(authService: auth),
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await _fillValidForm(
        tester,
        actual: 'Actual123',
        nueva: 'NuevaPass1',
        confirmar: 'NuevaPass1',
      );
      await _tapGuardar(tester);
      await tester.pumpAndSettle();

      expect(auth.callCount, 1);
      expect(auth.payloads.single.keys.toList(), [
        'contrasena_actual',
        'nueva_contrasena',
      ]);
      expect(auth.payloads.single.containsKey('confirmacion'), isFalse);
      expect(auth.payloads.single.containsKey('confirmar'), isFalse);
      expect(auth.lastActual, 'Actual123');
      expect(auth.lastNueva, 'NuevaPass1');
      expect(popped, isTrue);
    });

    testWidgets('error 400 muestra mensaje de contraseña incorrecta',
        (tester) async {
      final auth = _FakeAuthService(
        error: Exception('La contraseña actual es incorrecta'),
      );
      await _pumpScreen(tester, auth: auth);
      await _fillValidForm(tester);

      await _tapGuardar(tester);
      await tester.pumpAndSettle();

      expect(find.text('La contraseña actual es incorrecta'), findsOneWidget);
      expect(find.byType(CambiarContrasenaScreen), findsOneWidget);
    });

    testWidgets('error 401 SESSION_EXPIRED muestra mensaje', (tester) async {
      final auth = _FakeAuthService(
        error: Exception('SESSION_EXPIRED'),
      );
      await _pumpScreen(tester, auth: auth);
      await _fillValidForm(tester);

      await _tapGuardar(tester);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Tu sesión ha expirado. Por favor inicia sesión nuevamente',
        ),
        findsOneWidget,
      );
    });

    testWidgets('error 422 muestra mensaje de requisitos', (tester) async {
      final auth = _FakeAuthService(
        error: Exception('La nueva contraseña no cumple con los requisitos'),
      );
      await _pumpScreen(tester, auth: auth);
      await _fillValidForm(tester);

      await _tapGuardar(tester);
      await tester.pumpAndSettle();

      expect(
        find.text('La nueva contraseña no cumple con los requisitos'),
        findsOneWidget,
      );
    });

    testWidgets('tema oscuro renderiza formulario', (tester) async {
      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth, mode: ThemeMode.dark);

      expect(find.text('Guardar cambios'), findsOneWidget);
      expect(find.text('Requisitos de seguridad'), findsOneWidget);
    });

    testWidgets('sin overflow en layout estrecho', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final auth = _FakeAuthService();
      await _pumpScreen(tester, auth: auth);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Guardar cambios'), findsOneWidget);
    });
  });
}
