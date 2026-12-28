import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../ble/ultra_ble_service.dart';
import '../integrations/health_storage.dart';
import '../integrations/webhook_sync.dart';
import 'app_theme.dart';

class WebhookSyncTab extends StatefulWidget {
  final UltraBleService ble;
  final WebhookSyncService sync;
  final HealthStorageService? storage;

  const WebhookSyncTab({
    super.key,
    required this.ble,
    required this.sync,
    this.storage,
  });

  @override
  State<WebhookSyncTab> createState() => _WebhookSyncTabState();
}

class _WebhookSyncTabState extends State<WebhookSyncTab> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _tokenCtrl;
  late final TextEditingController _aliasCtrl;
  bool _obscureToken = true;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.sync.baseUrl);
    _tokenCtrl = TextEditingController(text: widget.sync.apiToken);
    _aliasCtrl = TextEditingController(text: widget.sync.deviceAlias);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _tokenCtrl.dispose();
    _aliasCtrl.dispose();
    super.dispose();
  }

  String _formatLastSync(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m às $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final profile = widget.storage?.physicalProfile;
    final snapshot = widget.ble.buildSnapshot();
    final jsonPreview = widget.sync.formatSnapshotJson(
      snapshot,
      profile: profile,
    );
    final savedHistory = widget.storage?.history ?? const <DailyHealthRecord>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Webhook / Sync HTTP',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text(
                        widget.sync.pendingCount > 0
                            ? '${widget.sync.pendingCount} na fila'
                            : widget.sync.isConfigured
                                ? 'Configurado'
                                : 'Desativado',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Envie passos, BPM, SpO₂, pressão, sono e bateria via HTTP POST JSON para seu próprio servidor, Home Assistant, n8n, Node-RED ou rede privada (LAN/Tailscale).',
                  style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                ),
                if (widget.sync.lastSyncAt != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        widget.sync.lastSyncOk
                            ? Icons.check_circle_outline
                            : Icons.error_outline,
                        size: 15,
                        color: widget.sync.lastSyncOk
                            ? const Color(0xFF22C55E)
                            : const Color(0xFFF59E0B),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Último envio: ${_formatLastSync(widget.sync.lastSyncAt!)}',
                        style: TextStyle(fontSize: 12, color: p.textSecondary),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Sincronização automática',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Envia automaticamente quando o relógio atualizar dados ou quando a rede ficar disponível.',
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                  ),
                  value: widget.sync.autoSyncEnabled,
                  onChanged: (v) => widget.sync.setAutoSyncEnabled(v),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL do Webhook (POST)',
                    hintText: 'https://seu-servidor.exemplo/webhook/saude',
                    helperText:
                        'HTTPS obrigatório para hosts públicos. HTTP permitido em localhost, LAN privada ou Tailscale.',
                    helperMaxLines: 2,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _tokenCtrl,
                  obscureText: _obscureToken,
                  decoration: InputDecoration(
                    labelText: 'Bearer Token (opcional)',
                    helperText:
                        'Enviado no cabeçalho Authorization: Bearer <token>',
                    helperMaxLines: 2,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureToken
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                      onPressed: () {
                        setState(() => _obscureToken = !_obscureToken);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _aliasCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Apelido do relógio (ex.: Ultra5 Pro)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final ok = await widget.sync.saveConfig(
                          baseUrl: _urlCtrl.text,
                          apiToken: _tokenCtrl.text,
                          deviceAlias: _aliasCtrl.text,
                        );
                        if (!mounted) return;
                        if (ok) {
                          setState(() {
                            _urlCtrl.text = widget.sync.baseUrl;
                          });
                        }
                      },
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: const Text('Salvar config'),
                    ),
                    FilledButton.icon(
                      onPressed: widget.sync.isSending
                          ? null
                          : () async {
                              final ok = await widget.sync.saveConfig(
                                baseUrl: _urlCtrl.text,
                                apiToken: _tokenCtrl.text,
                                deviceAlias: _aliasCtrl.text,
                              );
                              if (!ok) return;
                              if (mounted) {
                                setState(() {
                                  _urlCtrl.text = widget.sync.baseUrl;
                                });
                              }
                              await widget.sync.flushQueue(
                                currentSnapshot: snapshot,
                                profile: profile,
                              );
                            },
                      icon: widget.sync.isSending
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_upload_outlined, size: 18),
                      label: const Text('Enviar agora'),
                    ),
                    if (savedHistory.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: widget.sync.isSending
                            ? null
                            : () async {
                                final ok = await widget.sync.saveConfig(
                                  baseUrl: _urlCtrl.text,
                                  apiToken: _tokenCtrl.text,
                                  deviceAlias: _aliasCtrl.text,
                                );
                                if (!ok) return;
                                await widget.sync.syncHistoryRecords(
                                  savedHistory,
                                  profile: profile,
                                );
                              },
                        icon: const Icon(Icons.history, size: 18),
                        label: Text(
                          'Enviar histórico (${savedHistory.length > 30 ? 30 : savedHistory.length}d)',
                        ),
                      ),
                    if (widget.sync.pendingCount > 0)
                      OutlinedButton.icon(
                        onPressed: widget.sync.isSending
                            ? null
                            : () => widget.sync.clearQueue(),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Limpar fila'),
                      ),
                  ],
                ),
                if (widget.sync.lastStatus != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    widget.sync.lastStatus!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: widget.sync.lastSyncOk
                          ? const Color(0xFF22D3EE)
                          : const Color(0xFFF59E0B),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Preview do payload JSON real
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Payload JSON (open-ultra.health.v1)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copiar JSON',
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: jsonPreview),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Payload JSON copiado.'),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.codeBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SelectableText(
                    jsonPreview,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      height: 1.35,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
