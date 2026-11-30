// lib/features/auth/presentation/login_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/auth/auth_failure.dart';
import '../../../core/auth/session_coordinator.dart';
import '../../../data/services/auth_service.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/connection_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    AuthService? authService,
    ConnectionService? connectionService,
  })  : _authService = authService,
        _connectionService = connectionService;

  /// Inyectable solo para tests; en producción se usan servicios reales.
  final AuthService? _authService;
  final ConnectionService? _connectionService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // RUC fijo por defecto
  final _rucController = TextEditingController(text: '20426760984');
  final _usuarioController = TextEditingController();
  final _claveController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  late final AuthService _authService =
      widget._authService ?? AuthService();
  late final ConnectionService _connectionService =
      widget._connectionService ?? ConnectionService();
  bool _isLoading = false;
  bool _rememberMe = false;

  void _showBlockingLoader(String message) {
    showAppBlockingLoader(context, message: message);
  }

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    try {
      final savedCredentials = await _authService.getSavedCredentials();
      if (!mounted) return;
      if (savedCredentials == null) {
        // Sin Recordarme: RUC queda en el default del controlador; checkbox off.
        return;
      }
      // Recordarme: RUC + usuario + checkbox; contraseña nunca se prellena.
      setState(() {
        _rucController.text = savedCredentials['ruc'] ?? _rucController.text;
        _usuarioController.text = savedCredentials['usuario'] ?? '';
        _claveController.text = '';
        _rememberMe = true;
      });
    } catch (e) {
      // Error al cargar credenciales guardadas, continuar con valores por defecto
    }
  }

  void _login() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final String ruc = _rucController.text;
    final String usuario = _usuarioController.text;
    final String clave = _claveController.text;

    // Obtenemos la instancia del UserProvider para guardar los datos
    final userProvider = Provider.of<UserProvider>(context, listen: false);

    try {
      // Paso previo: obtener baseUrl dinámica del cliente (servidor central)
      _showBlockingLoader('Verificando cliente...');
      final baseUrlCliente = await _connectionService.obtenerBaseUrl(ruc);

      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      AppConfig().setBaseUrl(baseUrlCliente);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('base_url_cliente', baseUrlCliente);

      final userModel = await _authService.login(
        ruc: ruc,
        cusuar: usuario,
        dclave: clave,
      );

      // 🔹 Antes de usar context, verifica si el widget sigue montado
      if (!mounted) return;

      if (userModel.strMensaje.isEmpty) {
        // Login exitoso

        // Guardar o limpiar credenciales según "Recordarme"
        if (_rememberMe) {
          await _authService.saveCredentials(
            ruc: ruc,
            usuario: usuario,
          );
        } else {
          await _authService.clearSavedCredentials();
        }

        // Obtener correo del usuario desde SharedPreferences (ya se guardó en el login)
        final userEmail = prefs.getString('user_email');

        // 1. Guardar los datos del usuario, RUC y correo en el Provider
        await userProvider.setUser(
          userModel,
          ruc,
          email: userEmail,
          permisoRemoto: prefs.getBool('permiso_remoto'),
        );

        // T2.4: nueva identidad — invalidar revalidaciones previas y marcar OK.
        SessionCoordinator.instance.bumpGeneration();
        SessionCoordinator.instance.markValidatedNow();

        // 2. Registrar token FCM después del login exitoso
        final codigoTrabajador = userModel.strDato1;
        if (codigoTrabajador.isNotEmpty) {
          await NotificationService.registerTokenAfterLogin(codigoTrabajador);
        }
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Bienvenido, ${userModel.strDato2}!'),
            backgroundColor: AppColors.success,
          ),
        );
        // Gate post-login: muestra aviso pendiente antes del dashboard (si aplica)
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/post-login',
          (route) => false,
        );
      } else {
        // Login fallido por mensaje de la API
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error de acceso: ${userModel.strMensaje}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      try {
        if (Navigator.of(context, rootNavigator: true).canPop()) {
          Navigator.of(context, rootNavigator: true).pop();
        }
      } catch (_) {}

      final message = e is AuthException
          ? e.userFacingMessage
          : classifyTransportError(e).userFacingMessage;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _rucController.dispose();
    _usuarioController.dispose();
    _claveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final primaryText = isDark
        ? AppColors.textPrimaryDark
        : AppColors.textPrimaryLight;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenHorizontal,
              vertical: AppSpacing.xxl,
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: AppColors.primary
                              .withValues(alpha: isDark ? 0.28 : 0.12),
                          borderRadius: AppRadius.lgAll,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.business_rounded,
                          color: AppColors.primaryForeground(isDark: isDark),
                          size: 32,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'FIDESOFT',
                        key: const Key('login_brand'),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: AppTypography.fontDisplay,
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: AppColors.primaryForeground(isDark: isDark),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Sistema de Planillas y RR.HH.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTypography.fontBody,
                        fontSize: 15,
                        color: secondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppTextField(
                            key: const Key('field_ruc'),
                            controller: _rucController,
                            label: 'RUC de la Empresa',
                            prefixIcon: Icons.business_rounded,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                            enabled: !_isLoading,
                            validator: (value) =>
                                value!.isEmpty ? 'Ingrese RUC' : null,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('field_usuario'),
                            controller: _usuarioController,
                            label: 'Usuario',
                            prefixIcon: Icons.person_outline_rounded,
                            textInputAction: TextInputAction.next,
                            enabled: !_isLoading,
                            validator: (value) =>
                                value!.isEmpty ? 'Ingrese usuario' : null,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            key: const Key('field_clave'),
                            controller: _claveController,
                            label: 'Clave',
                            prefixIcon: Icons.lock_outline_rounded,
                            obscureText: true,
                            textInputAction: TextInputAction.done,
                            enabled: !_isLoading,
                            onFieldSubmitted: (_) {
                              if (!_isLoading) _login();
                            },
                            validator: (value) =>
                                value!.isEmpty ? 'Ingrese clave' : null,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Checkbox(
                                key: const Key('checkbox_recordarme'),
                                value: _rememberMe,
                                activeColor:
                                    AppColors.primaryForeground(isDark: isDark),
                                onChanged: _isLoading
                                    ? null
                                    : (value) {
                                        setState(() {
                                          _rememberMe = value ?? false;
                                        });
                                      },
                              ),
                              Text(
                                'Recordarme',
                                style: TextStyle(
                                  fontFamily: AppTypography.fontBody,
                                  fontSize: 14,
                                  color: primaryText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppButton(
                            key: const Key('btn_ingresar'),
                            label: 'INGRESAR',
                            isLoading: _isLoading,
                            onPressed: _isLoading ? null : _login,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
