import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/data/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AuthService auth;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    auth = AuthService();
  });

  test('Recordarme guarda RUC/usuario y nunca saved_clave', () async {
    await auth.saveCredentials(ruc: '20123456789', usuario: 'daniel');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('remember_me'), isTrue);
    expect(prefs.getString('saved_ruc'), '20123456789');
    expect(prefs.getString('saved_usuario'), 'daniel');
    expect(prefs.getString('saved_clave'), isNull);

    final saved = await auth.getSavedCredentials();
    expect(saved, isNotNull);
    expect(saved!['ruc'], '20123456789');
    expect(saved['usuario'], 'daniel');
    expect(saved.containsKey('clave'), isFalse);
  });

  test('getSavedCredentials elimina saved_clave residual y no la exige',
      () async {
    SharedPreferences.setMockInitialValues({
      'remember_me': true,
      'saved_ruc': '20999',
      'saved_usuario': 'ana',
      'saved_clave': 'legacy-password',
    });

    final saved = await auth.getSavedCredentials();
    expect(saved?['ruc'], '20999');
    expect(saved?['usuario'], 'ana');
    expect(saved?.containsKey('clave'), isFalse);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('saved_clave'), isNull);
  });

  test('clearSavedCredentials limpia Recordarme completo', () async {
    await auth.saveCredentials(ruc: '201', usuario: 'u');
    await auth.clearSavedCredentials();

    expect(await auth.getSavedCredentials(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('remember_me'), isFalse);
    expect(prefs.getString('saved_ruc'), isNull);
    expect(prefs.getString('saved_usuario'), isNull);
    expect(prefs.getString('saved_clave'), isNull);
  });

  test('saveCredentials nunca escribe saved_clave', () async {
    SharedPreferences.setMockInitialValues({
      'saved_clave': 'should-be-removed',
    });
    await auth.saveCredentials(ruc: '201', usuario: 'u');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('saved_clave'), isFalse);
    expect(prefs.getString('saved_clave'), isNull);
  });
}
