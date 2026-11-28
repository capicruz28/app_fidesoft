// lib/core/providers/user_provider.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models/user_model.dart';
import '../../data/services/auth_service.dart';

class UserProvider extends ChangeNotifier {
  UserModel? _currentUser;
  String _currentRUC = '';
  String _userEmail = '';
  List<String> _roles = [];
  bool _permisoRemoto = false;

  UserModel? get currentUser => _currentUser;
  String get currentRUC => _currentRUC;
  String get userEmail => _userEmail;
  List<String> get roles => _roles;
  bool get permisoRemoto => _permisoRemoto;

  String get userName => _currentUser?.strDato2 ?? 'Usuario General';

  String get email =>
      _userEmail.isNotEmpty ? _userEmail : 'usuario@fidesoft.com';

  Future<bool> esAprobador() async {
    return AuthService.esAprobador();
  }

  Future<bool> tieneRol(String rol) async {
    return AuthService.tieneRol(rol);
  }

  Future<void> setUser(
    UserModel user,
    String ruc, {
    String? email,
    bool? permisoRemoto,
  }) async {
    _currentUser = user;
    _currentRUC = ruc;
    if (email != null) {
      _userEmail = email;
    }

    final prefs = await SharedPreferences.getInstance();
    _roles = prefs.getStringList('user_roles') ?? [];
    _permisoRemoto = permisoRemoto ?? prefs.getBool('permiso_remoto') ?? false;

    if (_userEmail.isEmpty) {
      _userEmail = prefs.getString('user_email') ?? '';
    }

    notifyListeners();
  }

  Future<void> refreshFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final permiso = prefs.getBool('permiso_remoto') ?? false;

    if (_permisoRemoto != permiso ||
        _roles != (prefs.getStringList('user_roles') ?? [])) {
      _roles = prefs.getStringList('user_roles') ?? [];
      _permisoRemoto = permiso;

      final email = prefs.getString('user_email');
      if (email != null && email.isNotEmpty) {
        _userEmail = email;
      }

      notifyListeners();
    }
  }

  Future<void> setUserEmail(String email) async {
    _userEmail = email;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_email', email);
    notifyListeners();
  }

  void logout() {
    _currentUser = null;
    _currentRUC = '';
    _userEmail = '';
    _roles = [];
    _permisoRemoto = false;
    notifyListeners();
  }
}
