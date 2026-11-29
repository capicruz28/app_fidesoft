// lib/features/documentos/presentation/avisos_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../data/services/document_service.dart';
import '../../../data/services/auth_service.dart';
import 'pdf_viewer_screen.dart';

class AvisosScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;
  
  const AvisosScreen({
    super.key, 
    this.primaryColor = AppColors.primary,
    this.title = 'Avisos',
  });

  @override
  State<AvisosScreen> createState() => _AvisosScreenState();
}

class _AvisosScreenState extends State<AvisosScreen> {
  final DocumentService _documentService = DocumentService();
  
  bool _isLoading = false;
  List<Map<String, dynamic>> _avisos = [];
  Map<String, List<Map<String, dynamic>>> _avisosByType = {};

  @override
  void initState() {
    super.initState();
    _loadAvisos();
  }

  Future<void> _loadAvisos() async {
    setState(() {
      _isLoading = true;
      _avisos = [];
      _avisosByType = {};
    });

    try {
      final resultados = await _documentService.obtenerAvisos();
      final Map<String, List<Map<String, dynamic>>> groupedByType = {};
      
      for (final item in resultados) {
        final tipoDoc = (item['tipo_documento'] ?? '').toString();
        final tipoKey = tipoDoc.isEmpty ? 'Sin tipo' : tipoDoc;
        if (!groupedByType.containsKey(tipoKey)) {
          groupedByType[tipoKey] = [];
        }
        groupedByType[tipoKey]!.add(item);
      }

      setState(() {
        _avisos = resultados;
        _avisosByType = groupedByType;
      });
      
    } catch (e) {
      final errMsg = e.toString();
      if (errMsg.contains('SESSION_EXPIRED')) {
        final userProvider = Provider.of<UserProvider>(context, listen: false);
        userProvider.logout();
        final authService = AuthService();
        await authService.logout();
        await authService.clearSavedCredentials();
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
        return;
      }
      _showSnackBar('Error: ${errMsg.replaceAll("Exception: ", "")}', Colors.red);
      _avisos = [];
      _avisosByType = {};
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _viewAvisoPdf(Map<String, dynamic> aviso, Color primaryColor) async {
    final base64 = aviso['archivo_pdf_base64'] as String?;
    if (base64 == null || base64.isEmpty) {
      _showSnackBar('El documento no tiene archivo PDF disponible.', Colors.red);
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(
          base64Pdf: base64,
          title: aviso['descripcion'] ?? aviso['nombre_archivo'] ?? 'Aviso',
          primaryColor: primaryColor,
        ),
      ),
    );
  }

  void _showSnackBar(String message, Color color) {
    final mapped = color == Colors.green
        ? AppColors.success
        : (color == Colors.red ? AppColors.error : color);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: mapped,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final arguments = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final dynamicAppBarColor = arguments?['primaryColor'] as Color? ?? widget.primaryColor;
    final String screenTitle = arguments?['title'] as String? ?? widget.title;
    final primaryColor = dynamicAppBarColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          screenTitle,
          style: const TextStyle(
            fontFamily: AppTypography.fontDisplay,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _loadAvisos,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _buildAvisosList(primaryColor, isDark),
    );
  }

  Widget _buildDocTile(
    Map<String, dynamic> item,
    Color primaryColor,
    bool isDark,
  ) {
    final title = item['descripcion'] ?? item['nombre_archivo'] ?? 'Aviso';
    final fileName = item['nombre_archivo']?.toString();
    final showSubtitle =
        fileName != null && fileName != item['descripcion']?.toString();

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      onTap: _isLoading ? null : () => _viewAvisoPdf(item, primaryColor),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(Icons.campaign_rounded, color: primaryColor, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toString(),
                  style: TextStyle(
                    fontFamily: AppTypography.fontDisplay,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (showSubtitle) ...[
                  const SizedBox(height: 4),
                  Text(
                    fileName,
                    style: TextStyle(
                      fontFamily: AppTypography.fontBody,
                      fontSize: 12,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            color: isDark ? AppColors.secondary : AppColors.neutral,
          ),
        ],
      ),
    );
  }
  
  Widget _buildAvisosList(Color primaryColor, bool isDark) {
    if (_isLoading && _avisos.isEmpty) {
      return const AppLoading(message: 'Cargando avisos...');
    }

    if (_avisos.isEmpty) {
      return AppEmptyState(
        icon: Icons.campaign_outlined,
        title: 'Sin avisos',
        message: 'No se encontraron avisos.',
        actionLabel: 'Actualizar',
        onAction: _isLoading ? null : _loadAvisos,
      );
    }
    
    if (_avisosByType.isNotEmpty && _avisosByType.length > 1) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          AppSpacing.sm,
          AppSpacing.screenHorizontal,
          AppSpacing.xl,
        ),
        itemCount: _avisosByType.length,
        itemBuilder: (context, groupIndex) {
          final tipoKey = _avisosByType.keys.elementAt(groupIndex);
          final items = _avisosByType[tipoKey]!;
          
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: tipoKey,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              ),
              ...items.map((item) => _buildDocTile(item, primaryColor, isDark)),
            ],
          );
        },
      );
    }
    
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.sm,
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
      ),
      itemCount: _avisos.length,
      itemBuilder: (context, index) {
        final item = _avisos[index];
        return _buildDocTile(item, primaryColor, isDark);
      },
    );
  }
}
