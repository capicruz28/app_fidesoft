// lib/features/documentos/presentation/reglamentos_screen.dart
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

class ReglamentosScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;
  
  const ReglamentosScreen({
    super.key, 
    this.primaryColor = AppColors.primary,
    this.title = 'Reglamentos',
  });

  @override
  State<ReglamentosScreen> createState() => _ReglamentosScreenState();
}

class _ReglamentosScreenState extends State<ReglamentosScreen> {
  final DocumentService _documentService = DocumentService();
  
  bool _isLoading = false;
  List<Map<String, dynamic>> _reglamentos = [];
  Map<String, List<Map<String, dynamic>>> _reglamentosByType = {};

  @override
  void initState() {
    super.initState();
    _loadReglamentos();
  }

  Future<void> _loadReglamentos() async {
    setState(() {
      _isLoading = true;
      _reglamentos = [];
      _reglamentosByType = {};
    });

    try {
      final resultados = await _documentService.obtenerReglamentos();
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
        _reglamentos = resultados;
        _reglamentosByType = groupedByType;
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
      _reglamentos = [];
      _reglamentosByType = {};
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _viewReglamentoPdf(Map<String, dynamic> reglamento, Color primaryColor) async {
    final base64 = reglamento['archivo_pdf_base64'] as String?;
    if (base64 == null || base64.isEmpty) {
      _showSnackBar('El documento no tiene archivo PDF disponible.', Colors.red);
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(
          base64Pdf: base64,
          title: reglamento['descripcion'] ?? reglamento['nombre_archivo'] ?? 'Reglamento',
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
            onPressed: _isLoading ? null : _loadReglamentos,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _buildReglamentosList(primaryColor, isDark),
    );
  }

  Widget _buildDocTile(
    Map<String, dynamic> item,
    Color primaryColor,
    bool isDark,
  ) {
    final title =
        item['descripcion'] ?? item['nombre_archivo'] ?? 'Reglamento';
    final fileName = item['nombre_archivo']?.toString();
    final showSubtitle =
        fileName != null && fileName != item['descripcion']?.toString();

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      onTap: _isLoading ? null : () => _viewReglamentoPdf(item, primaryColor),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(Icons.rule_folder_rounded, color: primaryColor, size: 22),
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
  
  Widget _buildReglamentosList(Color primaryColor, bool isDark) {
    if (_isLoading && _reglamentos.isEmpty) {
      return const AppLoading(message: 'Cargando reglamentos...');
    }

    if (_reglamentos.isEmpty) {
      return AppEmptyState(
        icon: Icons.rule_folder_outlined,
        title: 'Sin reglamentos',
        message: 'No se encontraron reglamentos.',
        actionLabel: 'Actualizar',
        onAction: _isLoading ? null : _loadReglamentos,
      );
    }
    
    if (_reglamentosByType.isNotEmpty && _reglamentosByType.length > 1) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          AppSpacing.sm,
          AppSpacing.screenHorizontal,
          AppSpacing.xl,
        ),
        itemCount: _reglamentosByType.length,
        itemBuilder: (context, groupIndex) {
          final tipoKey = _reglamentosByType.keys.elementAt(groupIndex);
          final items = _reglamentosByType[tipoKey]!;
          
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
      itemCount: _reglamentos.length,
      itemBuilder: (context, index) {
        final item = _reglamentos[index];
        return _buildDocTile(item, primaryColor, isDark);
      },
    );
  }
}
