import 'package:flutter/material.dart';

import '../../../core/auth/auth_failure.dart';
import '../../../core/auth/session_cleanup.dart';
import '../../../core/auth/token_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_banner.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../data/models/aviso_pendiente_model.dart';
import '../../../data/services/avisos_service.dart';
import '../../../features/avisos/presentation/aviso_pendiente_screen.dart';

class PostLoginGateScreen extends StatefulWidget {
  const PostLoginGateScreen({
    super.key,
    AvisosService? avisosService,
    Future<bool?> Function(
      BuildContext context,
      AvisoPendiente aviso,
      Color primaryColor,
    )? presentAvisoForTest,
  })  : _avisosService = avisosService,
        _presentAvisoForTest = presentAvisoForTest;

  /// Inyectable solo para tests; en producción se usa [AvisosService] real.
  final AvisosService? _avisosService;

  /// Solo tests: sustituye el push a [AvisoPendienteScreen] para controlar
  /// el resultado de `pop` sin montar PDF. Producción no lo usa.
  final Future<bool?> Function(
    BuildContext context,
    AvisoPendiente aviso,
    Color primaryColor,
  )? _presentAvisoForTest;

  @override
  State<PostLoginGateScreen> createState() => _PostLoginGateScreenState();
}

class _PostLoginGateScreenState extends State<PostLoginGateScreen> {
  late final AvisosService _avisosService =
      widget._avisosService ?? AvisosService();
  bool _didRoute = false;
  String _error = '';
  bool _isAuthError = false;
  bool _busy = false;

  /// Política T2.3-D: tras login/autoLogin exitoso, un fallo de red/servidor
  /// en avisos no implica sesión inválida. Solo se ofrece "Continuar" si aún
  /// hay access token local (evidencia de sesión). Nunca tras sesión expirada.
  bool _canContinueWithLocalSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _verificarYAbrir();
    });
  }

  Future<void> _verificarYAbrir() async {
    if (_didRoute || _busy) return;
    setState(() {
      _error = '';
      _isAuthError = false;
      _canContinueWithLocalSession = false;
      _busy = true;
    });

    try {
      final resp = await _avisosService.obtenerAvisoPendiente();

      if (!mounted) return;
      _didRoute = true;

      if (resp.pendiente == true && resp.aviso != null) {
        final primaryColor = Theme.of(context).primaryColor;
        final bool? ok;
        if (widget._presentAvisoForTest != null) {
          ok = await widget._presentAvisoForTest!(
            context,
            resp.aviso!,
            primaryColor,
          );
        } else {
          ok = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => AvisoPendienteScreen(
                aviso: resp.aviso!,
                primaryColor: primaryColor,
              ),
            ),
          );
        }

        if (!mounted) return;
        if (ok == true) {
          _goDashboard();
        } else {
          // Si no aceptó, volver a intentar la verificación.
          _didRoute = false;
          setState(() => _busy = false);
          await _verificarYAbrir();
        }
      } else {
        _goDashboard();
      }
    } catch (e) {
      if (!mounted) return;

      if (isSessionExpiredError(e)) {
        setState(() {
          _busy = false;
          _isAuthError = true;
          _error = 'Tu sesión ha expirado. Debes iniciar sesión nuevamente.';
        });
        await SessionCleanup.endAndGoToLogin(
          context,
          reason: SessionClearReason.sessionExpired,
        );
        return;
      }

      final token = await TokenStorage.getAccessToken();
      final hasLocalSession = token != null && token.isNotEmpty;

      if (!mounted) return;
      setState(() {
        _busy = false;
        _isAuthError = false;
        _canContinueWithLocalSession = hasLocalSession;
        _error = e is AuthException
            ? e.userFacingMessage
            : e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted && !_didRoute) {
        setState(() => _busy = false);
      }
    }
  }

  void _goDashboard() {
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/dashboard',
      (route) => false,
    );
  }

  Future<void> _continuarConSesionLocal() async {
    final token = await TokenStorage.getAccessToken();
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      await SessionCleanup.endAndGoToLogin(
        context,
        reason: SessionClearReason.sessionExpired,
      );
      return;
    }
    _didRoute = true;
    _goDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasError = _error.isNotEmpty;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenHorizontal,
              vertical: AppSpacing.xxl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AppCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.primary
                              .withValues(alpha: isDark ? 0.28 : 0.12),
                          borderRadius: AppRadius.lgAll,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.mark_email_unread_outlined,
                          color: AppColors.primaryForeground(isDark: isDark),
                          size: 28,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'FIDESOFT',
                      key: const Key('gate_brand'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTypography.fontDisplay,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryForeground(isDark: isDark),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    if (!hasError) ...[
                      const AppLoading(
                        key: Key('gate_loading'),
                        message: 'Verificando avisos...',
                        size: 28,
                      ),
                    ] else ...[
                      AppErrorBanner(
                        key: const Key('gate_error_banner'),
                        message: _error,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (!_isAuthError) ...[
                        AppButton(
                          key: const Key('btn_reintentar'),
                          label: 'Reintentar',
                          onPressed: _busy ? null : _verificarYAbrir,
                        ),
                        if (_canContinueWithLocalSession) ...[
                          const SizedBox(height: AppSpacing.xs),
                          AppButton(
                            key: const Key('btn_continuar_sesion'),
                            label: 'Continuar',
                            variant: AppButtonVariant.text,
                            onPressed: _busy ? null : _continuarConSesionLocal,
                          ),
                        ],
                      ],
                    ],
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
