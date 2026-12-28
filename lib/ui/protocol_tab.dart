import 'package:material_ui/material_ui.dart';

import '../ble/ultra_ble_service.dart';
import 'app_theme.dart';
import 'watchface_renderer.dart';

class ProtocolTab extends StatefulWidget {
  final UltraBleService ble;

  const ProtocolTab({super.key, required this.ble});

  @override
  State<ProtocolTab> createState() => _ProtocolTabState();
}

class _ProtocolTabState extends State<ProtocolTab> {
  final _hexCtrl = TextEditingController(text: 'BC4801010000');
  bool _pushingProbe = false;

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  Future<void> _pushTempProbe() async {
    setState(() => _pushingProbe = true);
    try {
      final prevW = widget.ble.capabilities?.previewWidth ?? 160;
      final prevH = widget.ble.capabilities?.previewHeight ?? 189;
      final bin = await exportFieldProbeBcsDialBin(
        previewWidth: prevW,
        previewHeight: prevH,
      );
      await widget.ble.pushDialBin(bin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sonda t=0x02 enviada! Confira os números no Ultra5.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao enviar sonda: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _pushingProbe = false);
    }
  }

  Future<void> _sendRaw() async {
    final hex = _hexCtrl.text.trim();
    if (hex.isEmpty) return;
    try {
      await widget.ble.sendRawHex(hex);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao enviar: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final logs = widget.ble.packetLogs;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _hexCtrl,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Enviar frame HEX (ex.: BC4801010000)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: widget.ble.isConnected ? _sendRaw : null,
                child: const Text('TX'),
              ),
              IconButton(
                tooltip: 'Limpar log',
                onPressed: widget.ble.clearLogs,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: (widget.ble.isConnected && !_pushingProbe)
                  ? _pushTempProbe
                  : null,
              icon: _pushingProbe
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.thermostat_rounded, size: 18),
              label: Text(
                _pushingProbe
                    ? 'Enviando sonda...'
                    : 'Sondar Temperatura nativa (t=0x02: 02..0F)',
              ),
            ),
          ),
        ),
        Expanded(
          child: logs.isEmpty
              ? Center(
                  child: Text(
                    'Nenhum frame BLE capturado ainda.',
                    style: TextStyle(color: p.textMuted),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: logs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (ctx, i) {
                    final item = logs[i];
                    final badgeColor = item.isTx
                        ? const Color(0xFF0891B2)
                        : const Color(0xFF16A34A);
                    final ts =
                        '${item.timestamp.hour.toString().padLeft(2, '0')}:'
                        '${item.timestamp.minute.toString().padLeft(2, '0')}:'
                        '${item.timestamp.second.toString().padLeft(2, '0')}';

                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  item.isTx ? 'TX' : 'RX',
                                  style: TextStyle(
                                    color: badgeColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.summary,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                ts,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'monospace',
                                  color: p.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            item.hex,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
