// lib/features/documentos/presentation/certificados_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../data/models/document_model.dart';
import '../../../data/services/document_service.dart';
import '../../../data/services/auth_service.dart';
import 'pdf_viewer_screen.dart';

class CertificadosScreen extends StatefulWidget {
  final Color primaryColor;
  final String title;
  
  const CertificadosScreen({
    super.key, 
    this.primaryColor = AppColors.primary,
    this.title = 'Certificados',
  });

  @override
  State<CertificadosScreen> createState() => _CertificadosScreenState();
}

class _CertificadosScreenState extends State<CertificadosScreen> {
  final DocumentService _documentService = DocumentService();
  
  String? _selectedYear;
  bool _isLoading = false;
  List<DocumentModel> _certificates = [];
  // Mapa para agrupar certificados por tipo_documento
  Map<String, List<DocumentModel>> _certificatesByType = {};

  String _formatTipoDocumento(String? raw) {
    final s = (raw ?? '').trim();
    if (s.isEmpty) return 'Documento';
    final words = s.split(RegExp(r'\s+')).where((w) => w.trim().isNotEmpty);
    final formatted = words.map((w) {
      final lower = w.toLowerCase();
      // Mantener siglas específicas en mayúscula
      if (lower == 'cts') return 'CTS';
      if (lower.length <= 2) return w.toUpperCase();
      return lower[0].toUpperCase() + lower.substring(1);
    }).toList();
    return formatted.join(' ');
  }

  String _certSubtitle(DocumentModel doc) {
    final monthName = doc.monthName.trim();
    if (monthName.isEmpty) return 'Año ${doc.cannos}';
    return '$monthName ${doc.cannos}';
  }

  @override
  void initState() {
    super.initState();
    // Inicializar con el año más reciente de las opciones
    _selectedYear = _yearOptions.first;
  }

  // Genera opciones de año (últimos 5 años)
  List<String> get _yearOptions {
    final currentYear = DateTime.now().year;
    return List<String>.generate(5, (i) => (currentYear - i).toString());
  }

  // Función de búsqueda de certificados CTS usando el nuevo endpoint
  Future<void> _searchCertificates() async {
    if (_selectedYear == null) {
      _showSnackBar('Debe seleccionar un Año.', Colors.red);
      return;
    }

    setState(() {
      _isLoading = true;
      _certificates = [];
    });

    try {
      // Usar el nuevo endpoint (devuelve lista en "items": Mayo y/o Noviembre)
      final resultados = await _documentService.obtenerCertificadosCTS(
        anio: _selectedYear!,
      );

      final List<DocumentModel> docs = [];
      final Map<String, List<DocumentModel>> groupedByType = {};
      
      for (final resultado in resultados) {
        final nseman = resultado['nseman'] as String? ?? '0';
        final tipoDoc = (resultado['tipo_documento'] ?? '').toString();
        final mesRaw = (resultado['mes'] ?? '').toString().trim();
        final mesNormalizado = mesRaw.isEmpty ? '' : mesRaw.padLeft(2, '0');
        final mesDoc = nseman == '1'
            ? '05'
            : (nseman == '2' ? '11' : mesNormalizado);
        // dtpref se usa para el detalle/PDF; el listado se mostrará con tipo_documento
        final tituloCts = nseman == '1'
            ? 'Certificado CTS Mayo $_selectedYear'
            : (nseman == '2'
                ? 'Certificado CTS Noviembre $_selectedYear'
                : 'Certificado CTS $_selectedYear');
        final doc = DocumentModel(
          creguc: '',
          cannos: _selectedYear!,
          cmeses: mesDoc,
          ctraba: resultado['codigo_trabajador'] ?? '',
          ctpref: 'CTS',
          dtpref: tituloCts,
          ctpdoc: 'C',
          strBase64Doc: resultado['archivo_pdf_base64'] as String?,
          nseman: nseman,
          tipoDocumento: tipoDoc,
        );
        docs.add(doc);
        
        // Agrupar por tipo_documento
        final tipoKey = tipoDoc.isEmpty ? 'Sin tipo' : tipoDoc;
        if (!groupedByType.containsKey(tipoKey)) {
          groupedByType[tipoKey] = [];
        }
        groupedByType[tipoKey]!.add(doc);
      }

      setState(() {
        _certificates = docs;
        _certificatesByType = groupedByType;
      });

      _showSnackBar('Certificados CTS de $_selectedYear: ${docs.length} obtenido(s).', Colors.green);
      
    } catch (e) {
      final errMsg = e.toString();
      if (errMsg.contains('SESSION_EXPIRED')) {
        // Manejar sesión expirada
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
      _certificates = [];
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Función para ver el PDF del certificado
  Future<void> _viewCertificatePdf(DocumentModel doc, Color primaryColor) async {
    DocumentModel docToShow = doc;
    if (doc.strBase64Doc == null || doc.strBase64Doc!.isEmpty) {
      setState(() => _isLoading = true);
      try {
        final resultados = await _documentService.obtenerCertificadosCTS(anio: doc.cannos);
        Map<String, dynamic>? match;
        for (final m in resultados) {
          if ((m['nseman']?.toString() ?? '0') == doc.nseman) {
            match = m;
            break;
          }
        }
        match ??= resultados.isNotEmpty ? resultados.first : null;
        if (match != null) {
          final nseman = match['nseman'] as String? ?? '0';
          final tipoDoc = (match['tipo_documento'] ?? '').toString();
          final mesRaw = (match['mes'] ?? '').toString().trim();
          final mesNormalizado = mesRaw.isEmpty ? '' : mesRaw.padLeft(2, '0');
          final mesDoc = nseman == '1'
              ? '05'
              : (nseman == '2'
                  ? '11'
                  : (doc.cmeses.isNotEmpty ? doc.cmeses : mesNormalizado));
          final tituloCts = nseman == '1' ? 'Certificado CTS Mayo ${doc.cannos}' : (nseman == '2' ? 'Certificado CTS Noviembre ${doc.cannos}' : 'Certificado CTS ${doc.cannos}');
          docToShow = DocumentModel(
            creguc: doc.creguc,
            cannos: doc.cannos,
            cmeses: mesDoc,
            ctraba: doc.ctraba,
            ctpref: doc.ctpref,
            dtpref: tituloCts,
            ctpdoc: doc.ctpdoc,
            strBase64Doc: match['archivo_pdf_base64'] as String?,
            nseman: nseman,
            tipoDocumento: tipoDoc,
          );
        }
      } catch (e) {
        _showSnackBar('No se pudo obtener el PDF: ${e.toString().replaceAll("Exception: ", "")}', Colors.red);
        setState(() => _isLoading = false);
        return;
      } finally {
        setState(() => _isLoading = false);
      }
    }

    if (!mounted || docToShow.strBase64Doc == null || docToShow.strBase64Doc!.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfViewerScreen(
          base64Pdf: docToShow.strBase64Doc!,
          title: docToShow.certificadoCtsDisplayTitle,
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
    final arguments =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final dynamicAppBarColor =
        arguments?['primaryColor'] as Color? ?? widget.primaryColor;
    final String screenTitle =
        arguments?['title'] as String? ?? widget.title;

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
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Filtro de búsqueda',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontFamily: AppTypography.fontDisplay,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Año',
                      prefixIcon: Icon(Icons.calendar_today, size: 20),
                    ),
                    value: _selectedYear,
                    items: _yearOptions
                        .map(
                          (year) => DropdownMenuItem(
                            value: year,
                            child: Text(year),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedYear = value;
                        _certificates = [];
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Buscar Certificados',
                    icon: Icons.search,
                    isLoading: _isLoading,
                    onPressed: _isLoading || _selectedYear == null
                        ? null
                        : _searchCertificates,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _buildCertificateList(primaryColor, isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildDocTile(
    DocumentModel doc,
    Color primaryColor,
    bool isDark,
  ) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      onTap: _isLoading ? null : () => _viewCertificatePdf(doc, primaryColor),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(Icons.verified_user_rounded, color: primaryColor, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatTipoDocumento(doc.tipoDocumento),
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
                const SizedBox(height: 4),
                Text(
                  _certSubtitle(doc),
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

  Widget _buildCertificateList(Color primaryColor, bool isDark) {
    if (_isLoading && _certificates.isEmpty) {
      return const AppLoading(message: 'Buscando certificados...');
    }

    if (_certificates.isEmpty) {
      return AppEmptyState(
        icon: Icons.verified_user_outlined,
        title: 'Sin certificados',
        message: _selectedYear == null
            ? 'Seleccione un año para buscar.'
            : 'No se encontraron certificados para el año $_selectedYear.',
      );
    }

    if (_certificatesByType.isNotEmpty && _certificatesByType.length > 1) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          0,
          AppSpacing.screenHorizontal,
          AppSpacing.xl,
        ),
        itemCount: _certificatesByType.length,
        itemBuilder: (context, groupIndex) {
          final tipoKey = _certificatesByType.keys.elementAt(groupIndex);
          final docs = _certificatesByType[tipoKey]!;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: _formatTipoDocumento(tipoKey),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              ),
              ...docs.map((doc) => _buildDocTile(doc, primaryColor, isDark)),
            ],
          );
        },
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        0,
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
      ),
      itemCount: _certificates.length,
      itemBuilder: (context, index) {
        final doc = _certificates[index];
        return _buildDocTile(doc, primaryColor, isDark);
      },
    );
  }
}