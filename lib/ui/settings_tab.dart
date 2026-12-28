import 'package:material_ui/material_ui.dart';

import '../ble/ultra_ble_service.dart';
import '../integrations/health_storage.dart';
import '../integrations/webhook_sync.dart';
import '../integrations/weather_service.dart';
import 'app_theme.dart';
import 'webhook_sync_tab.dart';
import 'protocol_tab.dart';

class SettingsTab extends StatefulWidget {
  final UltraBleService ble;
  final WebhookSyncService webhookSync;
  final HealthStorageService storage;

  const SettingsTab({
    super.key,
    required this.ble,
    required this.webhookSync,
    required this.storage,
  });

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final OpenMeteoWeatherService _weather = OpenMeteoWeatherService();
  String _savedCity = '';

  @override
  void initState() {
    super.initState();
    _loadCity();
  }

  Future<void> _loadCity() async {
    final city = await _weather.loadSavedCity();
    if (mounted) setState(() => _savedCity = city);
  }

  String _themeLabel(String pref) {
    switch (pref) {
      case 'light':
        return 'Claro';
      case 'dark':
        return 'Escuro';
      default:
        return 'Seguir sistema';
    }
  }

  Future<void> _pickThemeMode() async {
    final p = AppPalette.of(context);
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aparência',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              for (final opt in const [
                ('system', 'Seguir sistema', 'Acompanha claro/escuro do celular'),
                ('light', 'Modo claro', 'Fundo claro em titânio suave'),
                ('dark', 'Modo escuro', 'Fundo preto OLED puro'),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(opt.$2),
                  subtitle: Text(opt.$3),
                  trailing: widget.storage.themeModePref == opt.$1
                      ? Icon(Icons.check_circle_rounded, color: p.accent)
                      : null,
                  onTap: () => Navigator.pop(ctx, opt.$1),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected != null) {
      await widget.storage.setThemeModePref(selected);
    }
  }

  Future<void> _editStepGoal() async {
    final ctrl = TextEditingController(text: '${widget.storage.stepGoal}');
    final val = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Meta diária de passos'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Passos por dia',
            hintText: 'Ex.: 8000',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (val != null && val >= 1000) {
      await widget.storage.setStepGoal(val);
      if (widget.ble.isConnected) {
        await widget.ble.setStepGoal(val);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Meta atualizada para $val passos.')),
        );
      }
    }
  }

  Future<void> _editUserName() async {
    final ctrl = TextEditingController(text: widget.storage.userName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Seu nome no relógio'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nome',
            hintText: 'Ex.: Alex',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name != null && name.isNotEmpty) {
      await widget.storage.setUserName(name);
      if (widget.ble.isConnected) {
        await widget.ble.setUserName(name);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Nome "$name" salvo.')),
        );
      }
    }
  }

  Future<void> _editPhysicalProfile() async {
    final current = widget.storage.physicalProfile;
    var isMale = current.isMale;
    final heightCtrl = TextEditingController(text: '${current.heightCm}');
    final weightCtrl = TextEditingController(text: '${current.weightKg}');
    final yearCtrl = TextEditingController(text: '${current.birthYear}');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Perfil físico'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('Masculino'),
                      selected: isMale,
                      onSelected: (_) => setDlgState(() => isMale = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('Feminino'),
                      selected: !isMale,
                      onSelected: (_) => setDlgState(() => isMale = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: heightCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Altura (cm)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: weightCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Peso (kg)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: yearCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Ano de nascimento',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final updated = current.copyWith(
        isMale: isMale,
        heightCm: int.tryParse(heightCtrl.text.trim()) ?? current.heightCm,
        weightKg: int.tryParse(weightCtrl.text.trim()) ?? current.weightKg,
        birthYear: int.tryParse(yearCtrl.text.trim()) ?? current.birthYear,
      );
      await widget.ble.applyUserProfile(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perfil físico salvo e sincronizado.')),
        );
      }
    }
    heightCtrl.dispose();
    weightCtrl.dispose();
    yearCtrl.dispose();
  }

  Future<void> _editDefaultCity() async {
    final ctrl = TextEditingController(text: _savedCity);
    final city = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cidade do clima automático'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Cidade',
            hintText: 'Ex.: São Paulo, Curitiba, Lisboa...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Atualizar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (city == null || city.isEmpty) return;

    try {
      if (widget.ble.isConnected) {
        final fetched = await widget.ble.syncAutoWeather(
          cityOverride: city,
          force: true,
        );
        if (fetched != null && mounted) {
          setState(() => _savedCity = fetched.cityName);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${fetched.cityName} (${fetched.currentTempC}°C) sincronizada no relógio.',
              ),
            ),
          );
        }
      } else {
        final fetched = await _weather.fetchByCity(city);
        if (mounted) {
          setState(() => _savedCity = fetched.cityName);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cidade padrão salva: ${fetched.cityName}.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível buscar a cidade: $e')),
        );
      }
    }
  }

  void _openWebhookSyncPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SubScreenShell(
          title: 'Webhook / Sync HTTP',
          listenable: Listenable.merge([
            widget.ble,
            widget.webhookSync,
            widget.storage,
          ]),
          builder: () => WebhookSyncTab(
            ble: widget.ble,
            sync: widget.webhookSync,
            storage: widget.storage,
          ),
        ),
      ),
    );
  }

  void _openBleConsolePage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SubScreenShell(
          title: 'Console BLE (Protocolo BC)',
          listenable: widget.ble,
          builder: () => ProtocolTab(ble: widget.ble),
        ),
      ),
    );
  }

  void _showTechnicalDetailsSheet() {
    final p = AppPalette.of(context);
    final ble = widget.ble;
    final cap = ble.capabilities;
    final gatt = ble.gattInfo;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.divider,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Hardware, Firmware & BLE',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                _TechRow('Plataforma SoC', 'Zhuhai JieLi (v05D6p000Ad0240)'),
                _TechRow('Modelo', ble.hardwareModel ?? '—'),
                _TechRow('Firmware', ble.firmwareVersion ?? '—'),
                _TechRow(
                  'Display LCD',
                  cap != null
                      ? '${cap.lcdWidth} × ${cap.lcdHeight} px'
                      : '240 × 294 px',
                ),
                _TechRow(
                  'Miniatura Preview',
                  cap != null
                      ? '${cap.previewWidth} × ${cap.previewHeight} px'
                      : '160 × 189 px',
                ),
                _TechRow('Partição Smartfaces', 'Blocos Flash de 16 KB (BCSDIAL)'),
                _TechRow('OTA JieLi (0xAE00)', 'Sem firmware oficial disponível'),
                if (gatt != null) ...[
                  Divider(height: 24, color: p.divider),
                  Text(
                    'Canal GATT ativo',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _TechRow('Service', gatt.serviceUuid, mono: true),
                  _TechRow('Write', gatt.writeCharUuid, mono: true),
                  _TechRow('Notify', gatt.notifyCharUuid, mono: true),
                  _TechRow(
                    'Modo TX',
                    gatt.writeWithoutResponse
                        ? 'Write Without Response'
                        : 'Write With Response',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _weatherSubtitle(UltraBleService ble) {
    final wx = ble.lastWeather;
    final at = ble.lastWeatherSyncAt;
    if (wx != null && at != null) {
      final hh = at.hour.toString().padLeft(2, '0');
      final mm = at.minute.toString().padLeft(2, '0');
      return '${wx.cityName} • ${wx.currentTempC}°C (enviado às $hh:$mm)';
    }
    if (_savedCity.isNotEmpty) {
      return '$_savedCity • atualiza ao conectar e a cada 1h';
    }
    return 'Configurar cidade (Open-Meteo sem chave)';
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final ble = widget.ble;
    final sync = widget.webhookSync;
    final storage = widget.storage;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        const _SettingsGroupHeader('Aparência & Perfil'),
        _SettingsGroupCard(
          children: [
            _SettingsRow(
              icon: Icons.contrast_rounded,
              iconColor: const Color(0xFF6366F1),
              title: 'Tema do aplicativo',
              subtitle: _themeLabel(storage.themeModePref),
              onTap: _pickThemeMode,
            ),
            _SettingsRow(
              icon: Icons.flag_rounded,
              iconColor: p.accent,
              title: 'Meta diária de passos',
              subtitle: '${storage.stepGoal} passos/dia',
              onTap: _editStepGoal,
            ),
            _SettingsRow(
              icon: Icons.person_outline_rounded,
              iconColor: const Color(0xFF0284C7),
              title: 'Nome no relógio',
              subtitle:
                  storage.userName.isNotEmpty ? storage.userName : 'Definir nome',
              onTap: _editUserName,
            ),
            _SettingsRow(
              icon: Icons.accessibility_new_rounded,
              iconColor: const Color(0xFF16A34A),
              title: 'Perfil físico',
              subtitle:
                  '${storage.physicalProfile.isMale ? 'Masc' : 'Fem'} • ${storage.physicalProfile.heightCm} cm • ${storage.physicalProfile.weightKg} kg',
              onTap: _editPhysicalProfile,
              showDivider: false,
            ),
          ],
        ),

        const SizedBox(height: 22),
        const _SettingsGroupHeader('Clima Automático & Segundo Plano'),
        _SettingsGroupCard(
          children: [
            _SettingsSwitchRow(
              icon: Icons.autorenew_rounded,
              iconColor: const Color(0xFFD97706),
              title: 'Clima automático',
              subtitle: 'Ao conectar, a cada 1h e quando o relógio pedir',
              value: storage.autoWeatherEnabled,
              onChanged: (v) => storage.setAutoWeatherEnabled(v),
            ),
            Divider(height: 1, indent: 62, endIndent: 14, color: p.divider),
            _SettingsSwitchRow(
              icon: Icons.my_location_rounded,
              iconColor: const Color(0xFF0284C7),
              title: 'Usar localização do celular (GPS)',
              subtitle: 'Atualiza cidade automaticamente ao viajar',
              value: storage.useGpsWeather,
              onChanged: (v) => storage.setUseGpsWeather(v),
            ),
            Divider(height: 1, indent: 62, endIndent: 14, color: p.divider),
            _SettingsRow(
              icon: Icons.wb_sunny_outlined,
              iconColor: const Color(0xFFD97706),
              title: 'Cidade padrão do clima',
              subtitle: _weatherSubtitle(ble),
              onTap: _editDefaultCity,
            ),
            _SettingsSwitchRow(
              icon: Icons.bolt_rounded,
              iconColor: const Color(0xFF16A34A),
              title: 'Manter conexão em 2º plano',
              subtitle: 'Evita que o Android corte clima e notificações',
              value: storage.keepAliveEnabled,
              onChanged: (v) => ble.setKeepAliveEnabled(v),
            ),
          ],
        ),

        const SizedBox(height: 22),
        const _SettingsGroupHeader('Saúde Aberta & Integrações'),
        _SettingsGroupCard(
          children: [
            _SettingsRow(
              icon: Icons.hub_rounded,
              iconColor: const Color(0xFF0891B2),
              title: 'Webhook / Sync HTTP',
              subtitle: sync.baseUrl.isNotEmpty
                  ? 'Endpoint configurado • ${sync.pendingCount} na fila'
                  : 'Pronto para integrar • ${sync.pendingCount} na fila offline',
              trailingBadge:
                  sync.pendingCount > 0 ? '${sync.pendingCount}' : null,
              onTap: _openWebhookSyncPage,
            ),
            _SettingsRow(
              icon: Icons.history_rounded,
              iconColor: const Color(0xFF7C3AED),
              title: 'Histórico local no aparelho',
              subtitle: storage.history.isEmpty
                  ? 'Nenhum dia salvo ainda'
                  : '${storage.history.length} registro(s) reais armazenados',
              showChevron: false,
              showDivider: false,
            ),
          ],
        ),

        const SizedBox(height: 22),
        const _SettingsGroupHeader('Técnico & Diagnóstico'),
        _SettingsGroupCard(
          children: [
            _SettingsRow(
              icon: Icons.memory_rounded,
              iconColor: const Color(0xFF64748B),
              title: 'Hardware, Firmware & GATT',
              subtitle: ble.firmwareVersion != null
                  ? '${ble.hardwareModel ?? 'Ultra5'} • ${ble.firmwareVersion}'
                  : 'Informações do SoC, tela e protocolo',
              onTap: _showTechnicalDetailsSheet,
            ),
            _SettingsRow(
              icon: Icons.terminal_rounded,
              iconColor: const Color(0xFF16A34A),
              title: 'Console BLE (Protocolo BC)',
              subtitle: '${ble.packetLogs.length} frame(s) TX/RX capturados',
              onTap: _openBleConsolePage,
              showDivider: false,
            ),
          ],
        ),

        const SizedBox(height: 26),
        Center(
          child: Column(
            children: [
              Text(
                'Open Ultra',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Companion open-source para Ultra5 • 100% dados reais',
                style: TextStyle(fontSize: 11.5, color: p.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SubScreenShell extends StatelessWidget {
  final String title;
  final Listenable listenable;
  final Widget Function() builder;

  const _SubScreenShell({
    required this.title,
    required this.listenable,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListenableBuilder(
            listenable: listenable,
            builder: (ctx, _) => builder(),
          ),
        ),
      ),
    );
  }
}

class _SettingsGroupHeader extends StatelessWidget {
  final String text;
  const _SettingsGroupHeader(this.text);

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: p.textMuted,
        ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsGroupCard({required this.children});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Column(children: children),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? trailingBadge;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool showDivider;

  const _SettingsRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.trailingBadge,
    this.onTap,
    this.showChevron = true,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 19, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 12, color: p.textMuted),
                      ),
                    ],
                  ),
                ),
                if (trailingBadge != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      trailingBadge!,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: p.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                if (showChevron)
                  Icon(Icons.chevron_right_rounded, size: 20, color: p.textMuted),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(height: 1, indent: 62, endIndent: 14, color: p.divider),
      ],
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _TechRow extends StatelessWidget {
  final String label;
  final String value;
  final bool mono;

  const _TechRow(this.label, this.value, {this.mono = false});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, color: p.textMuted),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: mono ? 11 : 12.5,
                fontFamily: mono ? 'monospace' : null,
                fontWeight: FontWeight.w500,
                color: p.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
