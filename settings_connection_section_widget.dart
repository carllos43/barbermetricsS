import 'package:flutter/material.dart';
import '../../../services/supabase_service.dart';
import '../../../theme/app_theme.dart';

/// Seção "Conexão Supabase" na tela de configurações.
/// Exibe status visual (verde/vermelho/amarelo) + botão de atualizar.
class SettingsConnectionSectionWidget extends StatefulWidget {
  const SettingsConnectionSectionWidget({super.key});

  @override
  State<SettingsConnectionSectionWidget> createState() =>
      _SettingsConnectionSectionWidgetState();
}

class _SettingsConnectionSectionWidgetState
    extends State<SettingsConnectionSectionWidget> {

  // Estados possíveis: 'checking' | 'connected' | 'error'
  String _status = 'checking';

  @override
  void initState() {
    super.initState();
    _checkConnection();
  }

  Future<void> _checkConnection() async {
    if (!mounted) return;
    setState(() => _status = 'checking');

    final ok = await SupabaseService.instance.testConnection();

    if (mounted) {
      setState(() => _status = ok ? 'connected' : 'error');
    }
  }

  // ── Propriedades visuais por status ───────────────────────
  Color get _dotColor {
    switch (_status) {
      case 'connected': return AppTheme.success;
      case 'error':     return AppTheme.error;
      default:          return AppTheme.warning;
    }
  }

  String get _statusText {
    switch (_status) {
      case 'connected': return 'Conectado ao Supabase';
      case 'error':     return 'Erro na conexão';
      default:          return 'Verificando...';
    }
  }

  Color get _statusTextColor {
    switch (_status) {
      case 'connected': return AppTheme.success;
      case 'error':     return AppTheme.error;
      default:          return AppTheme.warning;
    }
  }

  Color get _cardBorderColor {
    switch (_status) {
      case 'connected': return AppTheme.success.withAlpha(77);
      case 'error':     return AppTheme.error.withAlpha(77);
      default:          return AppTheme.warning.withAlpha(77);
    }
  }

  Color get _cardBgColor {
    switch (_status) {
      case 'connected': return AppTheme.successMuted;
      case 'error':     return AppTheme.errorMuted;
      default:          return AppTheme.warningMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header da seção ──────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppTheme.outlineVariant)),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_rounded, color: AppTheme.primary, size: 16),
                const SizedBox(width: 8),
                const Text(
                  'CONEXÃO SUPABASE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
          // ── Corpo ────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _cardBgColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _cardBorderColor),
              ),
              child: Row(
                children: [
                  // Indicador animado / ponto estático
                  _status == 'checking'
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.warning,
                          ),
                        )
                      : Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: _dotColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _dotColor.withAlpha(128),
                                blurRadius: 6,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                  const SizedBox(width: 12),
                  // Texto de status
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _statusText,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _statusTextColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'sxxssscassqlwxuelhic.supabase.co',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.onSurfaceMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Botão de atualizar
                  _status == 'checking'
                      ? const SizedBox(width: 36)
                      : InkWell(
                          onTap: _checkConnection,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceVariant,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.outline),
                            ),
                            child: const Icon(
                              Icons.refresh_rounded,
                              color: AppTheme.onSurfaceMuted,
                              size: 18,
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
