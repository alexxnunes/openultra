import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../ble/ultra_ble_service.dart';
import '../protocol/bcsdial.dart';
import 'app_theme.dart';
import 'watchface_renderer.dart';

class _OfficialDialEntry {
  final String id;
  final String name;
  final String category;
  final String binAsset;
  final String? previewAsset;
  final int sizeKb;
  final bool animated;
  final bool analog;
  final bool interactive;

  const _OfficialDialEntry({
    required this.id,
    required this.name,
    required this.category,
    required this.binAsset,
    required this.previewAsset,
    required this.sizeKb,
    required this.animated,
    required this.analog,
    required this.interactive,
  });

  factory _OfficialDialEntry.fromJson(Map<String, dynamic> m) =>
      _OfficialDialEntry(
        id: m['id'] as String,
        name: m['name'] as String,
        category: m['category'] as String? ?? 'Digital',
        binAsset: m['binAsset'] as String,
        previewAsset: m['previewAsset'] as String?,
        sizeKb: (m['sizeKb'] as num?)?.toInt() ?? 0,
        animated: m['animated'] as bool? ?? false,
        analog: m['analog'] as bool? ?? false,
        interactive: m['interactive'] as bool? ?? false,
      );
}

class SmartfaceTab extends StatefulWidget {
  final UltraBleService ble;
  final int stepGoal;

  const SmartfaceTab({
    super.key,
    required this.ble,
    this.stepGoal = 8000,
  });

  @override
  State<SmartfaceTab> createState() => _SmartfaceTabState();
}

class _SmartfaceTabState extends State<SmartfaceTab> {
  final ImagePicker _picker = ImagePicker();
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  int _subTab = 0; // 0 = Galeria, 1 = Catálogo (61), 2 = Estúdio
  int _featuredIndex = 0;
  bool _isPushing = false;
  bool _isProcessingPhoto = false;
  String? _installingId;
  String? _error;

  // Catálogo local de mostradores BCSDIAL oficiais (assets/dials/)
  List<_OfficialDialEntry> _officialDials = const [];
  bool _loadingOfficial = true;
  String _officialFilter = 'Todos';

  // Estado do Estúdio
  WatchFaceSpec _studioSpec = kWatchFaceCatalog[0]; // Ultra Pro padrão
  ui.Image? _customPhotoUiImage;

  static const _swatches = <(String, Color)>[
    ('Ultra', Color(0xFFFF6B00)),
    ('Oceano', Color(0xFF38BDF8)),
    ('Volt', Color(0xFFCCFF00)),
    ('Esmeralda', Color(0xFF22C55E)),
    ('Ouro', Color(0xFFE5BE73)),
    ('Carmim', Color(0xFFFF453A)),
    ('Rosa', Color(0xFFEC4899)),
    ('Titânio', Color(0xFFF8FAFC)),
  ];

  static const _collections = <(String key, String title, String subtitle)>[
    ('Ultra', 'Coleção Ultra', 'Bússola, altitude e telemetria OLED'),
    ('Clássicos', 'Clássicos & Analógicos', 'Ponteiros esculpidos em movimento real'),
    ('Design', 'Design watchOS', 'Tipografia expressiva, cor e horizonte solar'),
    ('Esporte', 'Saúde & Esporte', 'Anéis de atividade, tático e LCD retrô'),
  ];

  @override
  void initState() {
    super.initState();
    _loadOfficialCatalog();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  Future<void> _loadOfficialCatalog() async {
    try {
      final raw = await rootBundle.loadString('assets/dials/catalog.json');
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .whereType<Map<String, dynamic>>()
          .map(_OfficialDialEntry.fromJson)
          .toList();
      if (mounted) {
        setState(() {
          _officialDials = list;
          _loadingOfficial = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _officialDials = const [];
          _loadingOfficial = false;
        });
      }
    }
  }

  Future<void> _installOfficialDial(_OfficialDialEntry entry) async {
    if (!widget.ble.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Conecte seu Ultra5 na aba Relógio para instalar.'),
        ),
      );
      return;
    }

    setState(() {
      _installingId = entry.id;
      _isPushing = true;
      _error = null;
    });

    try {
      final data = await rootBundle.load(entry.binAsset);
      final bin = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      await widget.ble.pushDialBin(bin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${entry.name} instalada no Ultra5!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Falha ao instalar ${entry.name}: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _installingId = null;
          _isPushing = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _customPhotoUiImage?.dispose();
    super.dispose();
  }

  int? get _liveSteps => widget.ble.activity?.steps;
  int? get _liveHr => widget.ble.activity?.heartRateBpm;
  int? get _liveCal => widget.ble.activity?.caloriesKcal.round();
  int? get _liveBat => widget.ble.battery?.levelPercent;

  Future<void> _installSpec(WatchFaceSpec spec, {ui.Image? photo}) async {
    if (!widget.ble.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Conecte seu Ultra5 na aba Relógio para instalar.'),
        ),
      );
      return;
    }

    setState(() {
      _installingId = spec.id;
      _isPushing = true;
      _error = null;
    });

    try {
      final prevW = widget.ble.capabilities?.previewWidth ?? 160;
      final prevH = widget.ble.capabilities?.previewHeight ?? 189;
      final bin = await exportWatchFaceToBcsDialBin(
        spec: spec,
        photoImage: photo,
        previewWidth: prevW,
        previewHeight: prevH,
      );
      await widget.ble.pushDialBin(bin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${spec.name} instalada no Ultra5!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Falha ao instalar ${spec.name}: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _installingId = null;
          _isPushing = false;
        });
      }
    }
  }

  Future<void> _pickStudioPhoto() async {
    setState(() => _error = null);
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;

      setState(() => _isProcessingPhoto = true);
      final rawBytes = await picked.readAsBytes();
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) {
        throw Exception('Não foi possível abrir a imagem selecionada.');
      }

      // Recorta proporcionalmente para 240x294
      final resized = img.copyResizeCropSquare(decoded, size: 294);
      final cropped = img.copyCrop(
        resized,
        x: ((resized.width - 240) ~/ 2).clamp(0, resized.width),
        y: 0,
        width: 240.clamp(1, resized.width),
        height: 294.clamp(1, resized.height),
      );
      final pngBytes = Uint8List.fromList(img.encodePng(cropped));
      final codec = await ui.instantiateImageCodec(pngBytes);
      final frame = await codec.getNextFrame();

      _customPhotoUiImage?.dispose();
      setState(() {
        _customPhotoUiImage = frame.image;
        _studioSpec = _studioSpec.copyWith(
          name: 'Minha Foto',
          tagline: 'Foto personalizada • Ultra5',
          style: DialPresetStyle.photo,
          accent: const Color(0xFFFFFFFF),
          secondary: const Color(0xFFFFFFFF),
        );
        _isProcessingPhoto = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Erro ao carregar foto: $e';
        _isProcessingPhoto = false;
      });
    }
  }

  void _openFaceDetailSheet(WatchFaceSpec initialSpec) {
    final p = AppPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _WatchFaceDetailSheet(
        initialSpec: initialSpec,
        swatches: _swatches,
        isConnected: widget.ble.isConnected,
        isPushing: _isPushing,
        liveSteps: _liveSteps,
        liveHr: _liveHr,
        liveCal: _liveCal,
        liveBattery: _liveBat,
        onInstall: (customized) async {
          Navigator.pop(ctx);
          await _installSpec(customized);
        },
        onOpenStudio: (customized) {
          Navigator.pop(ctx);
          setState(() {
            _studioSpec = customized;
            _subTab = 2;
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final ble = widget.ble;
    final progress = ble.dialPushProgress;

    return Column(
      children: [
        // Seletor segmentado minimalista estilo iOS/watchOS
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                _SegmentPill(
                  label: 'Galeria',
                  icon: Icons.watch_rounded,
                  selected: _subTab == 0,
                  onTap: () => setState(() => _subTab = 0),
                ),
                _SegmentPill(
                  label: _officialDials.isNotEmpty
                      ? 'Ultra (${_officialDials.length})'
                      : 'Ultra',
                  icon: Icons.grid_view_rounded,
                  selected: _subTab == 1,
                  onTap: () => setState(() => _subTab = 1),
                ),
                _SegmentPill(
                  label: 'Estúdio',
                  icon: Icons.auto_awesome_rounded,
                  selected: _subTab == 2,
                  onTap: () => setState(() => _subTab = 2),
                ),
              ],
            ),
          ),
        ),

        // Barra de progresso BLE quando enviando mostrador ao Ultra5
        if (progress != null || ble.dialPushStatus != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.accent.withValues(alpha: 0.7)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.bluetooth_drive_rounded,
                        size: 16,
                        color: p.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ble.dialPushStatus ?? 'Enviando para o Ultra5...',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      if (progress != null)
                        Text(
                          '${(progress * 100).round()}%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.accent,
                          ),
                        ),
                    ],
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 5,
                        backgroundColor: p.divider,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: p.errorBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.errorBorder),
              ),
              child: Text(
                _error!,
                style: TextStyle(color: p.errorText, fontSize: 12.5),
              ),
            ),
          ),

        Expanded(
          child: _subTab == 0
              ? _buildGalleryView()
              : (_subTab == 1 ? _buildOfficialCatalogView() : _buildStudioView()),
        ),
      ],
    );
  }

  Widget _buildOfficialCatalogView() {
    final p = AppPalette.of(context);
    if (_loadingOfficial) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_officialDials.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Nenhum mostrador local encontrado em assets/dials/.',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textSecondary, fontSize: 13.5),
          ),
        ),
      );
    }

    final categories = ['Todos', 'Animado', 'Analógico', 'Digital'];
    final filtered = _officialFilter == 'Todos'
        ? _officialDials
        : _officialDials.where((d) => d.category == _officialFilter).toList();

    return Column(
      children: [
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final cat = categories[idx];
              final count = cat == 'Todos'
                  ? _officialDials.length
                  : _officialDials.where((d) => d.category == cat).length;
              final selected = _officialFilter == cat;
              return ChoiceChip(
                label: Text('$cat ($count)'),
                selected: selected,
                onSelected: (_) => setState(() => _officialFilter = cat),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.white : p.textSecondary,
                ),
                selectedColor: p.accent,
                backgroundColor: p.surface,
                side: BorderSide(color: selected ? p.accent : p.border),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.64,
            ),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final item = filtered[index];
              final isInstalling = _installingId == item.id;
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: item.animated
                        ? p.accent.withValues(alpha: 0.45)
                        : p.border,
                  ),
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                            width: 1.4,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: item.previewAsset != null
                              ? Image.asset(
                                  item.previewAsset!,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  height: double.infinity,
                                  errorBuilder: (_, _, _) => const Center(
                                    child: Icon(Icons.watch_rounded,
                                        color: Colors.white38, size: 32),
                                  ),
                                )
                              : const Center(
                                  child: Icon(Icons.watch_rounded,
                                      color: Colors.white38, size: 32),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          '${item.sizeKb} KB',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: p.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: item.animated
                                ? p.accent.withValues(alpha: 0.16)
                                : p.surfaceAlt,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.category,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: item.animated ? p.accent : p.textSecondary,
                            ),
                          ),
                        ),
                        if (item.interactive) ...[
                          const SizedBox(width: 4),
                          Icon(Icons.touch_app_rounded,
                              size: 12, color: p.textMuted),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 32,
                      child: FilledButton(
                        onPressed: _isPushing
                            ? null
                            : () => _installOfficialDial(item),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: isInstalling
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Instalar',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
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

  Widget _buildGalleryView() {
    final p = AppPalette.of(context);
    final featuredList = [
      kWatchFaceCatalog[0], // Ultra 3 (Sinais Vitais & Treino)
      kWatchFaceCatalog[1], // Ultra Pro (Ultra 2)
      kWatchFaceCatalog[3], // Modular Ultra
      kWatchFaceCatalog[2], // Wayfinder
    ];
    final featured = featuredList[_featuredIndex % featuredList.length];

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 32),
      children: [
        // Hero Destaque interativo (estilo Apple Watch Face Gallery)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  featured.accent.withValues(alpha: p.isDark ? 0.16 : 0.09),
                  p.surface,
                ],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: featured.accent.withValues(alpha: 0.30),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => _openFaceDetailSheet(featured),
                      child: UltraWatchBezel(
                        width: 112,
                        height: 137,
                        spec: featured,
                        now: _now,
                        liveSteps: _liveSteps,
                        liveHr: _liveHr,
                        liveCal: _liveCal,
                        liveBattery: _liveBat,
                        stepGoal: widget.stepGoal,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: featured.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'DESTAQUE • ${featured.collection.toUpperCase()}',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: p.isDark
                                    ? featured.accent
                                    : Color.lerp(
                                        featured.accent,
                                        Colors.black,
                                        0.25,
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            featured.name,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            featured.tagline,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  onPressed: _isPushing
                                      ? null
                                      : () => _installSpec(featured),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: featured.accent,
                                    foregroundColor:
                                        featured.accent.computeLuminance() > 0.6
                                            ? Colors.black
                                            : Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                  child: _installingId == featured.id
                                      ? const SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text(
                                          'Instalar',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: 'Cores e detalhes',
                                onPressed: () =>
                                    _openFaceDetailSheet(featured),
                                icon: const Icon(Icons.tune_rounded, size: 18),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < featuredList.length; i++)
                      GestureDetector(
                        onTap: () => setState(() => _featuredIndex = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _featuredIndex == i
                                ? p.surfaceAlt
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            featuredList[i].name,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: _featuredIndex == i
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: _featuredIndex == i
                                  ? p.textPrimary
                                  : p.textMuted,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 22),

        // Carrosséis horizontais por coleção (Apple Watch App style)
        for (final col in _collections) ...[
          _buildCollectionCarousel(
            title: col.$2,
            subtitle: col.$3,
            items: kWatchFaceCatalog
                .where((f) => f.collection == col.$1)
                .toList(),
          ),
          const SizedBox(height: 24),
        ],
      ],
    );
  }

  Widget _buildCollectionCarousel({
    required String title,
    required String subtitle,
    required List<WatchFaceSpec> items,
  }) {
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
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
              Text(
                '${items.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 236,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (ctx, i) {
              final face = items[i];
              final installing = _installingId == face.id;
              return GestureDetector(
                onTap: () => _openFaceDetailSheet(face),
                child: Container(
                  width: 148,
                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      UltraWatchBezel(
                        width: 102,
                        height: 125,
                        spec: face,
                        now: _now,
                        liveSteps: _liveSteps,
                        liveHr: _liveHr,
                        liveCal: _liveCal,
                        liveBattery: _liveBat,
                        stepGoal: widget.stepGoal,
                      ),
                      const Spacer(),
                      Text(
                        face.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          letterSpacing: -0.2,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        installing ? 'Instalando...' : 'Toque para abrir',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              installing ? FontWeight.w700 : FontWeight.w400,
                          color: installing ? p.accent : p.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStudioView() {
    final p = AppPalette.of(context);
    final spec = _studioSpec;
    final photo =
        spec.style == DialPresetStyle.photo ? _customPhotoUiImage : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.center,
              radius: 0.85,
              colors: [
                spec.accent.withValues(alpha: p.isDark ? 0.16 : 0.08),
                p.surface,
              ],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: p.border),
          ),
          child: Column(
            children: [
              UltraWatchBezel(
                width: 166,
                height: 203,
                spec: spec,
                now: _now,
                photoImage: photo,
                liveSteps: _liveSteps,
                liveHr: _liveHr,
                liveCal: _liveCal,
                liveBattery: _liveBat,
                stepGoal: widget.stepGoal,
              ),
              const SizedBox(height: 16),
              Text(
                spec.name,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Exportação fiel • Tipografia real + miniatura 160×189',
                style: TextStyle(fontSize: 11.5, color: p.textMuted),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isProcessingPhoto || _isPushing
                          ? null
                          : _pickStudioPhoto,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(
                        _isProcessingPhoto ? 'Preparando...' : 'Foto da galeria',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isPushing
                          ? null
                          : () => _installSpec(spec, photo: photo),
                      icon: const Icon(Icons.send_to_mobile_rounded, size: 18),
                      label: Text(_isPushing ? 'Enviando...' : 'Enviar ao Ultra5'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Seletor de base (mostradores prontos)
        const _SectionLabel('Base do mostrador'),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kWatchFaceCatalog.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final base = kWatchFaceCatalog[i];
              final active = spec.id == base.id &&
                  spec.style != DialPresetStyle.photo;
              return ChoiceChip(
                label: Text(base.name),
                selected: active,
                onSelected: (_) => setState(() => _studioSpec = base),
              );
            },
          ),
        ),
        const SizedBox(height: 18),

        // Cor principal
        const _SectionLabel('Cor principal'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final sw in _swatches)
              _ColorSwatchDot(
                color: sw.$2,
                label: sw.$1,
                selected: spec.accent.toARGB32() == sw.$2.toARGB32(),
                onTap: () => setState(
                  () => _studioSpec = _studioSpec.copyWith(accent: sw.$2),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),

        // Cor secundária (minutos / ponteiros)
        const _SectionLabel('Cor secundária (minutos / ponteiros)'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final sw in _swatches)
              _ColorSwatchDot(
                color: sw.$2,
                label: sw.$1,
                selected: spec.secondary.toARGB32() == sw.$2.toARGB32(),
                onTap: () => setState(
                  () => _studioSpec = _studioSpec.copyWith(secondary: sw.$2),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),

        if (spec.style == DialPresetStyle.photo) ...[
          const _SectionLabel('Estilo do relógio sobre a foto'),
          const SizedBox(height: 8),
          Row(
            children: [
              ChoiceChip(
                label: const Text('Digital'),
                selected: !spec.analog,
                onSelected: (_) => setState(
                  () => _studioSpec = _studioSpec.copyWith(analog: false),
                ),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Analógico'),
                selected: spec.analog,
                onSelected: (_) => setState(
                  () => _studioSpec = _studioSpec.copyWith(analog: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
        ],

        // Complicações nativas do Ultra5
        const _SectionLabel('Complicações ativas no relógio'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              label: const Text('Data'),
              selected: spec.showDate,
              onSelected: (v) => setState(
                () => _studioSpec = _studioSpec.copyWith(showDate: v),
              ),
            ),
            if (!spec.analog)
              FilterChip(
                label: const Text('Segundos'),
                selected: spec.showSeconds,
                onSelected: (v) => setState(
                  () => _studioSpec = _studioSpec.copyWith(showSeconds: v),
                ),
              ),
            FilterChip(
              label: const Text('Bateria'),
              selected: spec.showBattery,
              onSelected: (v) => setState(
                () => _studioSpec = _studioSpec.copyWith(showBattery: v),
              ),
            ),
            FilterChip(
              label: const Text('Passos'),
              selected: spec.showSteps,
              onSelected: (v) => setState(
                () => _studioSpec = _studioSpec.copyWith(showSteps: v),
              ),
            ),
            FilterChip(
              label: const Text('Batimentos'),
              selected: spec.showHeartRate,
              onSelected: (v) => setState(
                () => _studioSpec = _studioSpec.copyWith(showHeartRate: v),
              ),
            ),
            FilterChip(
              label: const Text('Calorias'),
              selected: spec.showCalories,
              onSelected: (v) => setState(
                () => _studioSpec = _studioSpec.copyWith(showCalories: v),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WatchFaceDetailSheet extends StatefulWidget {
  final WatchFaceSpec initialSpec;
  final List<(String, Color)> swatches;
  final bool isConnected;
  final bool isPushing;
  final int? liveSteps;
  final int? liveHr;
  final int? liveCal;
  final int? liveBattery;
  final ValueChanged<WatchFaceSpec> onInstall;
  final ValueChanged<WatchFaceSpec> onOpenStudio;

  const _WatchFaceDetailSheet({
    required this.initialSpec,
    required this.swatches,
    required this.isConnected,
    required this.isPushing,
    required this.liveSteps,
    required this.liveHr,
    required this.liveCal,
    required this.liveBattery,
    required this.onInstall,
    required this.onOpenStudio,
  });

  @override
  State<_WatchFaceDetailSheet> createState() => _WatchFaceDetailSheetState();
}

class _WatchFaceDetailSheetState extends State<_WatchFaceDetailSheet> {
  late WatchFaceSpec _spec = widget.initialSpec;
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.divider,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 18),
              UltraWatchBezel(
                width: 158,
                height: 193,
                spec: _spec,
                now: _now,
                liveSteps: widget.liveSteps,
                liveHr: widget.liveHr,
                liveCal: widget.liveCal,
                liveBattery: widget.liveBattery,
              ),
              const SizedBox(height: 16),
              Text(
                _spec.name,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _spec.tagline,
                style: TextStyle(fontSize: 13, color: p.textSecondary),
              ),
              const SizedBox(height: 18),
              // Paleta instantânea de cores
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final sw in widget.swatches)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: _ColorSwatchDot(
                          color: sw.$2,
                          label: sw.$1,
                          selected:
                              _spec.accent.toARGB32() == sw.$2.toARGB32(),
                          onTap: () => setState(
                            () => _spec = _spec.copyWith(accent: sw.$2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Complicações rápidas
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  FilterChip(
                    label: const Text('Data'),
                    selected: _spec.showDate,
                    onSelected: (v) =>
                        setState(() => _spec = _spec.copyWith(showDate: v)),
                  ),
                  FilterChip(
                    label: const Text('Bateria'),
                    selected: _spec.showBattery,
                    onSelected: (v) =>
                        setState(() => _spec = _spec.copyWith(showBattery: v)),
                  ),
                  FilterChip(
                    label: const Text('Passos'),
                    selected: _spec.showSteps,
                    onSelected: (v) =>
                        setState(() => _spec = _spec.copyWith(showSteps: v)),
                  ),
                  FilterChip(
                    label: const Text('BPM'),
                    selected: _spec.showHeartRate,
                    onSelected: (v) =>
                        setState(() => _spec = _spec.copyWith(showHeartRate: v)),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: widget.isPushing
                      ? null
                      : () => widget.onInstall(_spec),
                  icon: const Icon(Icons.download_rounded, size: 19),
                  label: Text(
                    widget.isConnected
                        ? 'Instalar no Ultra5'
                        : 'Conecte o Ultra5 para instalar',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () => widget.onOpenStudio(_spec),
                  icon: const Icon(Icons.brush_outlined, size: 17),
                  label: const Text('Abrir no Estúdio avançado'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.surfaceAlt : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? p.accent : p.textMuted,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? p.textPrimary : p.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
        color: p.textSecondary,
      ),
    );
  }
}

class _ColorSwatchDot extends StatelessWidget {
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ColorSwatchDot({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 34,
          height: 34,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? p.textPrimary : p.border,
              width: selected ? 2.2 : 1.0,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black12, width: 0.5),
            ),
          ),
        ),
      ),
    );
  }
}
