import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../protocol/bcsdial.dart';

/// Definição completa de uma Smartface inspirada nos mostradores do watchOS
/// (https://support.apple.com/pt-br/guide/watch/apde9218b440/watchos) e esportivos.
class WatchFaceSpec {
  final String id;
  final String name;
  final String collection; // 'Ultra', 'Clássicos', 'Design', 'Esporte'
  final String tagline;
  final DialPresetStyle style;
  final Color accent;
  final Color secondary;
  final bool analog;
  final bool showDate;
  final bool showSeconds;
  final bool showBattery;
  final bool showSteps;
  final bool showHeartRate;
  final bool showCalories;

  const WatchFaceSpec({
    required this.id,
    required this.name,
    required this.collection,
    required this.tagline,
    required this.style,
    required this.accent,
    required this.secondary,
    this.analog = false,
    this.showDate = true,
    this.showSeconds = false,
    this.showBattery = true,
    this.showSteps = true,
    this.showHeartRate = true,
    this.showCalories = false,
  });

  WatchFaceSpec copyWith({
    String? name,
    String? tagline,
    DialPresetStyle? style,
    Color? accent,
    Color? secondary,
    bool? analog,
    bool? showDate,
    bool? showSeconds,
    bool? showBattery,
    bool? showSteps,
    bool? showHeartRate,
    bool? showCalories,
  }) =>
      WatchFaceSpec(
        id: id,
        name: name ?? this.name,
        collection: collection,
        tagline: tagline ?? this.tagline,
        style: style ?? this.style,
        accent: accent ?? this.accent,
        secondary: secondary ?? this.secondary,
        analog: analog ?? this.analog,
        showDate: showDate ?? this.showDate,
        showSeconds: showSeconds ?? this.showSeconds,
        showBattery: showBattery ?? this.showBattery,
        showSteps: showSteps ?? this.showSteps,
        showHeartRate: showHeartRate ?? this.showHeartRate,
        showCalories: showCalories ?? this.showCalories,
      );
}

/// Catálogo curado de 16 mostradores distintos com arquitetura gráfica própria.
const List<WatchFaceSpec> kWatchFaceCatalog = [
  // Coleção Ultra
  WatchFaceSpec(
    id: 'ultra_3',
    name: 'Ultra 3',
    collection: 'Ultra',
    tagline: 'Sinais Vitais & Treino • 100% dados reais',
    style: DialPresetStyle.ultra3,
    accent: Color(0xFF2DD4BF),
    secondary: Color(0xFFFFFFFF),
    showSeconds: false,
    showCalories: true,
  ),
  WatchFaceSpec(
    id: 'ultra_pro',
    name: 'Ultra Pro',
    collection: 'Ultra',
    tagline: 'Apple Watch Ultra 2 • Grade modular & ECG',
    style: DialPresetStyle.ultraPro,
    accent: Color(0xFFFF6B00),
    secondary: Color(0xFFFFFFFF),
    showSeconds: true,
    showCalories: true,
  ),
  WatchFaceSpec(
    id: 'wayfinder',
    name: 'Wayfinder',
    collection: 'Ultra',
    tagline: 'Bússola 360° • Analógico tático',
    style: DialPresetStyle.wayfinder,
    accent: Color(0xFFFF6B00),
    secondary: Color(0xFFF8FAFC),
    analog: true,
    showCalories: false,
  ),
  WatchFaceSpec(
    id: 'modular_ultra',
    name: 'Modular Ultra',
    collection: 'Ultra',
    tagline: 'Escala de altitude • Telemetria OLED',
    style: DialPresetStyle.modularUltra,
    accent: Color(0xFFFF6B00),
    secondary: Color(0xFFFFFFFF),
    showSeconds: true,
    showCalories: true,
  ),
  WatchFaceSpec(
    id: 'modular_ocean',
    name: 'Modular Ocean',
    collection: 'Ultra',
    tagline: 'Profundidade • Ciano & Titânio',
    style: DialPresetStyle.modularUltra,
    accent: Color(0xFF38BDF8),
    secondary: Color(0xFFF1F5F9),
    showSeconds: true,
    showCalories: true,
  ),

  // Coleção Clássicos & Analógicos
  WatchFaceSpec(
    id: 'california',
    name: 'California',
    collection: 'Clássicos',
    tagline: 'Algarismos romanos & arábicos',
    style: DialPresetStyle.california,
    accent: Color(0xFFE5BE73),
    secondary: Color(0xFFF8F4EA),
    analog: true,
    showSteps: false,
    showHeartRate: false,
  ),
  WatchFaceSpec(
    id: 'chronograph_pro',
    name: 'Chronograph Pro',
    collection: 'Clássicos',
    tagline: 'Taquímetro • 3 sub-mostradores',
    style: DialPresetStyle.chronographPro,
    accent: Color(0xFFFF453A),
    secondary: Color(0xFFFFFFFF),
    analog: true,
    showCalories: false,
  ),
  WatchFaceSpec(
    id: 'meridian',
    name: 'Meridian',
    collection: 'Clássicos',
    tagline: 'Preto puro OLED • Índices refinados',
    style: DialPresetStyle.meridian,
    accent: Color(0xFFFF6B00),
    secondary: Color(0xFFF8FAFC),
    analog: true,
    showBattery: false,
    showSteps: false,
  ),
  WatchFaceSpec(
    id: 'metropolitan',
    name: 'Metropolitan',
    collection: 'Clássicos',
    tagline: 'Trilho ferroviário • Clássico executivo',
    style: DialPresetStyle.metropolitan,
    accent: Color(0xFFE09F67),
    secondary: Color(0xFFF8FAFC),
    analog: true,
    showSteps: false,
    showHeartRate: false,
  ),

  // Coleção Design watchOS
  WatchFaceSpec(
    id: 'flux',
    name: 'Flux',
    collection: 'Design',
    tagline: 'Horizonte vivo • Tipografia watchOS 11',
    style: DialPresetStyle.fluxWatch,
    accent: Color(0xFF0EA5E9),
    secondary: Color(0xFFEC4899),
    showSteps: false,
    showHeartRate: false,
  ),
  WatchFaceSpec(
    id: 'solar_dial',
    name: 'Solar Dial',
    collection: 'Design',
    tagline: 'Arco astronômico em tempo real',
    style: DialPresetStyle.solarDial,
    accent: Color(0xFFFACC15),
    secondary: Color(0xFFFFFFFF),
    showSteps: false,
    showHeartRate: false,
  ),
  WatchFaceSpec(
    id: 'numerals_duo',
    name: 'Numerals Duo',
    collection: 'Design',
    tagline: 'Dois tons em escala monumental',
    style: DialPresetStyle.numeralsDuo,
    accent: Color(0xFF22D3EE),
    secondary: Color(0xFFFB7185),
    showDate: false,
    showSteps: false,
    showHeartRate: false,
  ),
  WatchFaceSpec(
    id: 'nike_digital',
    name: 'Nike Volt',
    collection: 'Design',
    tagline: 'Tipografia cinética • Grade esportiva',
    style: DialPresetStyle.nikeDigital,
    accent: Color(0xFFCCFF00),
    secondary: Color(0xFFFFFFFF),
    showSeconds: true,
    showCalories: false,
  ),

  // Coleção Saúde & Esporte
  WatchFaceSpec(
    id: 'activity_digital',
    name: 'Atividade',
    collection: 'Esporte',
    tagline: 'Anéis de movimento • watchOS',
    style: DialPresetStyle.activityDigital,
    accent: Color(0xFFA3E635),
    secondary: Color(0xFFFFFFFF),
    showSeconds: true,
    showCalories: true,
  ),
  WatchFaceSpec(
    id: 'garmin_fenix',
    name: 'Fenix Tactical',
    collection: 'Esporte',
    tagline: 'Instrumentação tática • Alta densidade',
    style: DialPresetStyle.garminTactical,
    accent: Color(0xFF22C55E),
    secondary: Color(0xFFFFFFFF),
    showSeconds: true,
    showCalories: true,
  ),
  WatchFaceSpec(
    id: 'gshock_retro',
    name: 'G-Shock DW-5600',
    collection: 'Esporte',
    tagline: 'Moldura octogonal • LCD clássico',
    style: DialPresetStyle.gshockRetro,
    accent: Color(0xFFFACC15),
    secondary: Color(0xFFD9F99D),
    showSeconds: true,
    showCalories: true,
  ),
];

/// Renderizador de alta fidelidade (240x294 lógico) que desenha cada mostrador
/// com arquitetura gráfica própria.
///
/// Quando `drawLiveOverlay == false`, desenha apenas o fundo/moldura/escala para
/// exportar no `.bin` BCSDIAL (os dados dinâmicos vêm dos widgets nativos do Ultra5).
/// Quando `drawLiveOverlay == true`, exibe apenas a hora real do sistema e dados
/// reais lidos do relógio — sem valores fictícios quando desconectado.
class WatchFacePainter extends CustomPainter {
  final WatchFaceSpec spec;
  final DateTime now;
  final ui.Image? photoImage;
  final bool drawLiveOverlay;
  final int? liveSteps;
  final int? liveHr;
  final int? liveCal;
  final int? liveBattery;
  final int stepGoal;

  const WatchFacePainter({
    required this.spec,
    required this.now,
    this.photoImage,
    this.drawLiveOverlay = true,
    this.liveSteps,
    this.liveHr,
    this.liveCal,
    this.liveBattery,
    this.stepGoal = 8000,
  });

  String get _hh => now.hour.toString().padLeft(2, '0');
  String get _mm => now.minute.toString().padLeft(2, '0');
  String get _ss => now.second.toString().padLeft(2, '0');
  String get _ddmm =>
      '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}';

  String get _weekdayShort {
    const days = ['SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB', 'DOM'];
    return days[(now.weekday - 1).clamp(0, 6)];
  }

  String get _batText => liveBattery != null ? '$liveBattery%' : '--%';
  String get _stepsText => liveSteps != null ? '$liveSteps' : '----';
  String get _hrText => (liveHr != null && liveHr! > 0) ? '$liveHr' : '--';
  String get _calText => liveCal != null ? '$liveCal' : '---';

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240.0, size.height / 294.0);

    switch (spec.style) {
      case DialPresetStyle.ultra3:
        _paintUltra3(canvas);
        break;
      case DialPresetStyle.ultraPro:
        _paintUltraPro(canvas);
        break;
      case DialPresetStyle.wayfinder:
        _paintWayfinder(canvas);
        break;
      case DialPresetStyle.california:
        _paintCalifornia(canvas);
        break;
      case DialPresetStyle.chronographPro:
        _paintChronograph(canvas);
        break;
      case DialPresetStyle.meridian:
        _paintMeridian(canvas);
        break;
      case DialPresetStyle.metropolitan:
        _paintMetropolitan(canvas);
        break;
      case DialPresetStyle.fluxWatch:
        _paintFlux(canvas);
        break;
      case DialPresetStyle.solarDial:
        _paintSolar(canvas);
        break;
      case DialPresetStyle.numeralsDuo:
        _paintNumeralsDuo(canvas);
        break;
      case DialPresetStyle.nikeDigital:
        _paintNikeDigital(canvas);
        break;
      case DialPresetStyle.activityDigital:
        _paintActivityDigital(canvas);
        break;
      case DialPresetStyle.garminTactical:
        _paintGarminTactical(canvas);
        break;
      case DialPresetStyle.gshockRetro:
        _paintGShock(canvas);
        break;
      case DialPresetStyle.photo:
        _paintPhotoFace(canvas);
        break;
      default:
        _paintModularUltra(canvas);
        break;
    }

    canvas.restore();
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset pos, {
    required double fontSize,
    required Color color,
    FontWeight weight = FontWeight.w700,
    FontStyle fontStyle = FontStyle.normal,
    bool center = false,
    bool monospace = false,
    double letterSpacing = 0,
    List<Shadow>? shadows,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: weight,
          fontStyle: fontStyle,
          fontFamily: monospace ? 'monospace' : null,
          letterSpacing: letterSpacing,
          fontFeatures: const [FontFeature.tabularFigures()],
          shadows: shadows,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final offset = center
        ? Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2)
        : pos;
    tp.paint(canvas, offset);
  }

  void _drawAnalogHands(
    Canvas canvas,
    Offset c,
    double radius, {
    required Color mainColor,
    required Color secColor,
    bool hollowTips = false,
    bool dressStyle = false,
  }) {
    final hourA =
        ((now.hour % 12) + now.minute / 60.0) * math.pi / 6 - math.pi / 2;
    final minA =
        (now.minute + now.second / 60.0) * math.pi / 30 - math.pi / 2;
    final secA = now.second * math.pi / 30 - math.pi / 2;

    // Sombra sutil sob os ponteiros para profundidade real
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    // Ponteiro das horas
    final hEnd = Offset(
      c.dx + math.cos(hourA) * radius * 0.50,
      c.dy + math.sin(hourA) * radius * 0.50,
    );
    canvas.drawLine(
      c.translate(0, 2),
      hEnd.translate(0, 2),
      shadowPaint
        ..strokeWidth = dressStyle ? 5.5 : 8.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      c,
      hEnd,
      Paint()
        ..color = mainColor
        ..strokeWidth = dressStyle ? 5.2 : 7.8
        ..strokeCap = StrokeCap.round,
    );
    if (hollowTips) {
      canvas.drawLine(
        Offset(
          c.dx + math.cos(hourA) * radius * 0.16,
          c.dy + math.sin(hourA) * radius * 0.16,
        ),
        Offset(
          c.dx + math.cos(hourA) * radius * 0.43,
          c.dy + math.sin(hourA) * radius * 0.43,
        ),
        Paint()
          ..color = const Color(0xFF07090D)
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round,
      );
    }

    // Ponteiro dos minutos
    final mEnd = Offset(
      c.dx + math.cos(minA) * radius * 0.79,
      c.dy + math.sin(minA) * radius * 0.79,
    );
    canvas.drawLine(
      c.translate(0, 2),
      mEnd.translate(0, 2),
      shadowPaint
        ..strokeWidth = dressStyle ? 3.8 : 5.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      c,
      mEnd,
      Paint()
        ..color = mainColor
        ..strokeWidth = dressStyle ? 3.6 : 5.4
        ..strokeCap = StrokeCap.round,
    );
    if (hollowTips) {
      canvas.drawLine(
        Offset(
          c.dx + math.cos(minA) * radius * 0.18,
          c.dy + math.sin(minA) * radius * 0.18,
        ),
        Offset(
          c.dx + math.cos(minA) * radius * 0.71,
          c.dy + math.sin(minA) * radius * 0.71,
        ),
        Paint()
          ..color = const Color(0xFF07090D)
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round,
      );
    }

    // Ponteiro dos segundos com contrapeso
    final sTail = Offset(
      c.dx - math.cos(secA) * radius * 0.20,
      c.dy - math.sin(secA) * radius * 0.20,
    );
    final sEnd = Offset(
      c.dx + math.cos(secA) * radius * 0.88,
      c.dy + math.sin(secA) * radius * 0.88,
    );
    canvas.drawLine(
      sTail,
      sEnd,
      Paint()
        ..color = secColor
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c, 5.6, Paint()..color = secColor);
    canvas.drawCircle(c, 2.3, Paint()..color = const Color(0xFF040609));
  }

  /// Desenha o ícone vetorial nítido do corredor (Workout watchOS) em neon-lima.
  void _drawRunnerIcon(Canvas canvas, Offset c, {double scale = 1.0, Color color = const Color(0xFFB8FF00)}) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale, scale);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Cabeça
    canvas.drawCircle(const Offset(4.5, -11.5), 3.3, Paint()..color = color);
    // Tronco inclinado para frente
    canvas.drawLine(const Offset(2.0, -5.5), const Offset(-2.0, 2.5), p);
    // Braços em corrida
    final arms = Path()
      ..moveTo(-8.5, -3.5)
      ..lineTo(-2.5, -6.5)
      ..lineTo(3.5, -4.5)
      ..lineTo(8.5, -1.5);
    canvas.drawPath(arms, p..strokeWidth = 2.8);
    // Perna traseira
    final backLeg = Path()
      ..moveTo(-2.0, 2.5)
      ..lineTo(-7.0, 6.5)
      ..lineTo(-10.5, 11.5);
    canvas.drawPath(backLeg, p..strokeWidth = 3.1);
    // Perna dianteira flexionada
    final frontLeg = Path()
      ..moveTo(-1.5, 2.5)
      ..lineTo(5.0, 6.5)
      ..lineTo(3.0, 13.0);
    canvas.drawPath(frontLeg, p..strokeWidth = 3.1);
    canvas.restore();
  }

  /// Desenha um pequeno coração vetorial nítido (evita fallback de fonte/emoji).
  void _drawHeartIcon(Canvas canvas, Offset c, {double size = 6.0, Color color = const Color(0xFFFF375F)}) {
    final path = Path()
      ..moveTo(c.dx, c.dy + size * 0.65)
      ..cubicTo(
        c.dx - size * 1.15,
        c.dy - size * 0.1,
        c.dx - size * 0.75,
        c.dy - size * 0.95,
        c.dx,
        c.dy - size * 0.35,
      )
      ..cubicTo(
        c.dx + size * 0.75,
        c.dy - size * 0.95,
        c.dx + size * 1.15,
        c.dy - size * 0.1,
        c.dx,
        c.dy + size * 0.65,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  // -1. ULTRA 3 (Apple Watch Ultra 3 — Sinais Vitais & Treino, 100% dados reais)
  void _paintUltra3(Canvas canvas) {
    // Fundo preto puro OLED (#000000)
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF000000),
    );

    // 1. Escalas perimetrais finas (Sinais Vitais à esquerda, Treino à direita)
    // Trecho reto vertical esquerdo (y=58..236) e direito (y=58..236)
    for (var i = 0; i <= 44; i++) {
      final y = 58.0 + i * 4.0;
      final isMajor = i % 10 == 0;
      final inLeftBlue = y >= 132 && y <= 162;
      final inRightBlue = y >= 142 && y <= 166;
      if (!inLeftBlue) {
        canvas.drawLine(
          Offset(10, y),
          Offset(isMajor ? 18.5 : 14.5, y),
          Paint()
            ..color = isMajor
                ? Colors.white.withValues(alpha: 0.78)
                : Colors.white.withValues(alpha: 0.30)
            ..strokeWidth = isMajor ? 1.4 : 0.9
            ..strokeCap = StrokeCap.round,
        );
      }
      if (!inRightBlue) {
        canvas.drawLine(
          Offset(230, y),
          Offset(isMajor ? 221.5 : 225.5, y),
          Paint()
            ..color = isMajor
                ? Colors.white.withValues(alpha: 0.78)
                : Colors.white.withValues(alpha: 0.30)
            ..strokeWidth = isMajor ? 1.4 : 0.9
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Curvas sutis de ticks nos 4 cantos (acompanhando a curvatura física do Ultra5)
    void drawCornerTicks(Offset center, double startRad, double sweepRad) {
      const steps = 6;
      for (var k = 0; k <= steps; k++) {
        final a = startRad + sweepRad * (k / steps);
        final p1 = Offset(center.dx + math.cos(a) * 32, center.dy + math.sin(a) * 32);
        final p2 = Offset(center.dx + math.cos(a) * 36.5, center.dy + math.sin(a) * 36.5);
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.38)
            ..strokeWidth = 0.95
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    drawCornerTicks(const Offset(46, 56), math.pi, math.pi * 0.34); // topo-esq
    drawCornerTicks(const Offset(194, 56), -math.pi * 0.34, math.pi * 0.34); // topo-dir
    drawCornerTicks(const Offset(46, 238), math.pi * 0.66, math.pi * 0.34); // base-esq
    drawCornerTicks(const Offset(194, 238), 0, math.pi * 0.34); // base-dir

    // Pílula azul/ciano Sinais Vitais na escala esquerda
    final leftPill = RRect.fromRectAndRadius(
      const Rect.fromLTWH(9.5, 134, 8.0, 26),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      leftPill,
      Paint()
        ..color = const Color(0xFF0EA5E9).withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
    );
    canvas.drawRRect(
      leftPill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
        ).createShader(const Rect.fromLTWH(9.5, 134, 8.0, 26)),
    );
    canvas.drawCircle(const Offset(13.5, 139), 2.0, Paint()..color = Colors.black);
    canvas.drawCircle(const Offset(13.5, 155), 2.0, Paint()..color = Colors.black);

    // Indicador azul/ciano Treino na escala direita
    final rightPill = RRect.fromRectAndRadius(
      const Rect.fromLTWH(222.5, 144, 8.0, 20),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      rightPill,
      Paint()
        ..color = const Color(0xFF0EA5E9).withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
    );
    canvas.drawRRect(
      rightPill,
      Paint()..color = const Color(0xFF0EA5E9),
    );
    canvas.drawCircle(const Offset(226.5, 159), 2.0, Paint()..color = Colors.black);

    // Rótulos sutis nos 4 cantos (idênticos ao Apple Watch Ultra 3)
    _drawText(canvas, 'SINAIS VITAIS', const Offset(62, 19),
        fontSize: 7.2, color: Colors.white.withValues(alpha: 0.56), weight: FontWeight.w700, letterSpacing: 0.5, center: true);
    _drawText(canvas, 'TREINO', const Offset(182, 19),
        fontSize: 7.2, color: Colors.white.withValues(alpha: 0.56), weight: FontWeight.w700, letterSpacing: 0.5, center: true);
    _drawText(canvas, 'TÍPICO', const Offset(56, 278),
        fontSize: 7.5, color: const Color(0xFF38BDF8), weight: FontWeight.w700, letterSpacing: 0.5, center: true);
    _drawText(canvas, 'ESTÁVEL', const Offset(184, 278),
        fontSize: 7.5, color: const Color(0xFF38BDF8), weight: FontWeight.w700, letterSpacing: 0.5, center: true);

    // Mini ícone circular de status no topo-centro
    canvas.drawCircle(const Offset(120, 19), 5.5, Paint()..color = const Color(0xFFCBD5E1));
    for (var k = -1; k <= 1; k++) {
      canvas.drawLine(
        Offset(120 + k * 2.2, 21.5 - (k == 0 ? 4.5 : 2.5)),
        Offset(120 + k * 2.2, 21.5),
        Paint()
          ..color = const Color(0xFF0F172A)
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round,
      );
    }

    // 2. Dois-pontos ':' nítido branco do relógio digital (10:09)
    canvas.drawCircle(const Offset(120, 81), 3.2, Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(120, 101), 3.2, Paint()..color = Colors.white);

    // 3. Card Central Largo "Prontidão / Passos" (192x64, estilo Apple Watch Ultra 3)
    const cardRect = Rect.fromLTWH(24, 132, 192, 64);
    final cardRRect = RRect.fromRectAndRadius(cardRect, const Radius.circular(18));
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1D2026), Color(0xFF14161B)],
        ).createShader(cardRect),
    );
    canvas.save();
    canvas.clipRRect(cardRRect);
    canvas.drawLine(
      const Offset(36, 133),
      const Offset(204, 133),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.10)
        ..strokeWidth = 1.0,
    );
    canvas.restore();
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..color = const Color(0xFF2B2F38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    // Arco meia-lua aberta à esquerda do card (no .bin o t=0x03 f=0x06 desenha o nível real da bateria por cima!)
    const gaugeCenter = Offset(59, 168);
    if (drawLiveOverlay) {
      canvas.drawArc(
        Rect.fromCircle(center: gaugeCenter, radius: 22),
        math.pi * 0.92,
        math.pi * 1.16,
        false,
        Paint()
          ..color = const Color(0xFF333742)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.0
          ..strokeCap = StrokeCap.round,
      );
      final batFrac = liveBattery != null ? (liveBattery! / 100.0).clamp(0.08, 1.0) : 0.75;
      final endA = math.pi * 0.92 + math.pi * 1.16 * batFrac;
      canvas.drawArc(
        Rect.fromCircle(center: gaugeCenter, radius: 22),
        math.pi * 0.92,
        math.pi * 1.16 * batFrac,
        false,
        Paint()
          ..color = spec.accent.withValues(alpha: 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.0
          ..strokeCap = StrokeCap.round,
      );
      final dot = Offset(
        gaugeCenter.dx + math.cos(endA) * 22,
        gaugeCenter.dy + math.sin(endA) * 22,
      );
      canvas.drawCircle(dot, 3.6, Paint()..color = spec.accent);
    }

    // Título "Passos" centralizado na área direita do card (afastado da meia-lua de bateria)
    _drawText(
      canvas,
      'Passos',
      const Offset(155, 150),
      fontSize: 13.5,
      color: Colors.white,
      weight: FontWeight.w700,
      center: true,
    );

    // 4. Três Complicações Circulares na base (idênticas à foto do Apple Watch Ultra 3)
    // Esquerda: BPM (coração vermelho + número branco real + BPM vermelho)
    const leftC = Offset(56, 236);
    canvas.drawCircle(leftC, 27, Paint()..color = const Color(0xFF17191E));
    _drawHeartIcon(canvas, const Offset(56, 218), size: 5.5, color: const Color(0xFFFF375F));
    _drawText(canvas, 'BPM', const Offset(56, 253),
        fontSize: 8.5, color: const Color(0xFFFF375F), weight: FontWeight.w800, center: true);

    // Centro: Temperatura nativa ao vivo (t=0x02 f=0x0A, ícone termômetro/sol + valor branco + °C)
    const midC = Offset(120, 236);
    canvas.drawCircle(midC, 27, Paint()..color = const Color(0xFF17191E));
    canvas.drawCircle(
      midC,
      25.5,
      Paint()
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    // Micro sol/temperatura em cima (y=218)
    canvas.drawCircle(const Offset(120, 218), 3.0, Paint()..color = const Color(0xFF38BDF8));
    for (var k = 0; k < 8; k++) {
      final a = k * math.pi / 4;
      canvas.drawLine(
        Offset(120 + math.cos(a) * 4.4, 218 + math.sin(a) * 4.4),
        Offset(120 + math.cos(a) * 6.0, 218 + math.sin(a) * 6.0),
        Paint()
          ..color = const Color(0xFF38BDF8)
          ..strokeWidth = 1.0
          ..strokeCap = StrokeCap.round,
      );
    }
    _drawText(canvas, '°C', const Offset(120, 253),
        fontSize: 8.5, color: const Color(0xFF38BDF8), weight: FontWeight.w800, center: true);

    // Direita: Anel arco-íris watchOS + KCAL real no centro + micro sol/chama laranja embaixo
    const rightC = Offset(184, 236);
    canvas.drawCircle(rightC, 27, Paint()..color = const Color(0xFF17191E));
    canvas.drawArc(
      Rect.fromCircle(center: rightC, radius: 22.5),
      math.pi * 0.72,
      math.pi * 1.56,
      false,
      Paint()
        ..shader = const SweepGradient(
          startAngle: 0,
          endAngle: 2 * math.pi,
          colors: [
            Color(0xFFA855F7),
            Color(0xFF22C55E),
            Color(0xFFFACC15),
            Color(0xFFFF6B00),
            Color(0xFFEC4899),
            Color(0xFFA855F7),
          ],
          transform: GradientRotation(math.pi * 0.5),
        ).createShader(Rect.fromCircle(center: rightC, radius: 22.5))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round,
    );
    // Micro ícone solar/energia laranja na abertura inferior do anel arco-íris
    canvas.drawCircle(const Offset(184, 256), 2.8, Paint()..color = const Color(0xFFFF9500));
    for (var k = 0; k < 8; k++) {
      final a = k * math.pi / 4;
      canvas.drawLine(
        Offset(184 + math.cos(a) * 4.0, 256 + math.sin(a) * 4.0),
        Offset(184 + math.cos(a) * 5.6, 256 + math.sin(a) * 5.6),
        Paint()
          ..color = const Color(0xFFFF9500)
          ..strokeWidth = 1.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // 5. Dados dinâmicos reais no preview do app
    if (drawLiveOverlay) {
      if (spec.showDate) {
        _drawText(
          canvas,
          '$_weekdayShort. $_ddmm',
          const Offset(120, 46),
          fontSize: 13.5,
          color: Colors.white,
          weight: FontWeight.w700,
          letterSpacing: 0.4,
          center: true,
        );
      }
      _drawText(
        canvas,
        _hh,
        const Offset(74, 91),
        fontSize: 64,
        color: Colors.white,
        weight: FontWeight.w700,
        letterSpacing: -1.5,
        center: true,
      );
      _drawText(
        canvas,
        _mm,
        const Offset(166, 91),
        fontSize: 64,
        color: Colors.white,
        weight: FontWeight.w700,
        letterSpacing: -1.5,
        center: true,
      );
      if (spec.showBattery) {
        final batNum = liveBattery != null ? '$liveBattery' : '--';
        _drawText(
          canvas,
          batNum,
          const Offset(59, 165),
          fontSize: 15.5,
          color: spec.accent,
          weight: FontWeight.w800,
          center: true,
        );
      }
      if (spec.showSteps) {
        _drawText(
          canvas,
          _stepsText,
          const Offset(155, 173),
          fontSize: 19,
          color: spec.accent,
          weight: FontWeight.w900,
          center: true,
        );
      }
      if (spec.showHeartRate) {
        _drawText(
          canvas,
          _hrText,
          const Offset(56, 236),
          fontSize: 18,
          color: Colors.white,
          weight: FontWeight.w800,
          center: true,
        );
      }
      _drawText(
        canvas,
        '--',
        const Offset(120, 236),
        fontSize: 18,
        color: Colors.white,
        weight: FontWeight.w800,
        center: true,
      );
      if (spec.showCalories) {
        _drawText(
          canvas,
          _calText,
          const Offset(184, 235),
          fontSize: 16,
          color: Colors.white,
          weight: FontWeight.w800,
          center: true,
        );
      }
    }
  }

  // 0. ULTRA PRO (Apple Watch Ultra 2 Modular Ultra — sem números estáticos fictícios)
  void _paintUltraPro(Canvas canvas) {
    // Fundo preto puro OLED (#000000) edge-to-edge
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF000000),
    );
    // Halo ambiental sutil no centro do mostrador
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.10),
          radius: 0.72,
          colors: [
            spec.accent.withValues(alpha: 0.09),
            const Color(0xFF000000),
          ],
        ).createShader(const Rect.fromLTWH(0, 0, 240, 294)),
    );

    // 1. Escalas laterais graduadas de precisão (assinatura do Modular Ultra da Apple)
    for (var i = 0; i <= 30; i++) {
      final y = 54.0 + i * 6.0; // y = 54..234
      final isMajor = i % 5 == 0;
      final isActiveZone = i >= 12 && i <= 24;
      // Escala esquerda (elevação / segundos)
      canvas.drawLine(
        Offset(8, y),
        Offset(isMajor ? 16 : 12.5, y),
        Paint()
          ..color = isMajor
              ? (isActiveZone ? spec.accent : Colors.white.withValues(alpha: 0.72))
              : (isActiveZone
                  ? spec.accent.withValues(alpha: 0.42)
                  : const Color(0xFF334155))
          ..strokeWidth = isMajor ? 1.8 : 1.0
          ..strokeCap = StrokeCap.round,
      );
      // Escala direita (profundidade / precisão)
      canvas.drawLine(
        Offset(232, y),
        Offset(isMajor ? 224 : 227.5, y),
        Paint()
          ..color = isMajor
              ? Colors.white.withValues(alpha: 0.62)
              : const Color(0xFF283345)
          ..strokeWidth = isMajor ? 1.5 : 1.0
          ..strokeCap = StrokeCap.round,
      );
    }
    // Marcador triangular laranja de altitude na escala esquerda
    final leftTri = Path()
      ..moveTo(19.5, 144)
      ..lineTo(14.5, 140.5)
      ..lineTo(14.5, 147.5)
      ..close();
    canvas.drawPath(leftTri, Paint()..color = spec.accent);

    // 2. Complicação Topo-Esquerda: Anel circular de Bateria (#30D158 — 5 níveis reais no .bin via t=0x03 f=0x06)
    const batCenter = Offset(48, 36);
    canvas.drawCircle(
      batCenter,
      20,
      Paint()..color = const Color(0xFF0E141D),
    );
    if (drawLiveOverlay) {
      canvas.drawCircle(
        batCenter,
        18,
        Paint()
          ..color = const Color(0xFF102A18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6,
      );
      final batSweep = liveBattery != null
          ? 2 * math.pi * (liveBattery! / 100.0).clamp(0.08, 1.0)
          : 2 * math.pi * 0.82;
      canvas.drawArc(
        Rect.fromCircle(center: batCenter, radius: 18),
        -math.pi / 2,
        batSweep,
        false,
        Paint()
          ..color = const Color(0xFF30D158)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round,
      );
    }
    if (spec.showBattery) {
      _drawText(
        canvas,
        '%',
        const Offset(57.5, 36.5),
        fontSize: 10.5,
        color: const Color(0xFF30D158),
        weight: FontWeight.w800,
        center: true,
      );
    }

    // 3. Complicação Topo-Direita: Mini 3 Anéis de Atividade watchOS
    const actCenter = Offset(192, 36);
    canvas.drawCircle(
      actCenter,
      20,
      Paint()..color = const Color(0xFF0E141D),
    );
    canvas.drawCircle(
      actCenter,
      20,
      Paint()
        ..color = const Color(0xFF232D3F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    const miniRings = [
      (14.0, Color(0xFFFF2D55), 0.84),
      (9.5, Color(0xFFA3E635), 0.72),
      (5.0, Color(0xFF06B6D4), 0.62),
    ];
    for (final mr in miniRings) {
      canvas.drawCircle(
        actCenter,
        mr.$1,
        Paint()
          ..color = mr.$2.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0,
      );
      canvas.drawArc(
        Rect.fromCircle(center: actCenter, radius: mr.$1),
        -math.pi / 2,
        2 * math.pi * mr.$3,
        false,
        Paint()
          ..color = mr.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // 4. Dois-pontos ':' nítido do relógio digital inline (HH:MM)
    canvas.drawCircle(
      const Offset(108, 86),
      3.4,
      Paint()..color = spec.accent,
    );
    canvas.drawCircle(
      const Offset(108, 106),
      3.4,
      Paint()..color = spec.accent,
    );

    // 5. Card Central Largo — Telemetria Cardíaca watchOS (192x68)
    const centerRect = Rect.fromLTWH(24, 136, 192, 68);
    final centerRRect =
        RRect.fromRectAndRadius(centerRect, const Radius.circular(16));
    canvas.drawRRect(
      centerRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A2230), Color(0xFF0F141E), Color(0xFF0A0D14)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(centerRect),
    );
    canvas.save();
    canvas.clipRRect(centerRRect);
    canvas.drawLine(
      const Offset(36, 137.2),
      const Offset(204, 137.2),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..strokeWidth = 1.0,
    );
    // Grade horizontal sutil de ECG/gráfico no lado direito do card
    for (var gy = 160.0; gy <= 192; gy += 10) {
      canvas.drawLine(
        Offset(100, gy),
        Offset(206, gy),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.08)
          ..strokeWidth = 0.8,
      );
    }
    canvas.restore();
    canvas.drawRRect(
      centerRRect,
      Paint()
        ..color = const Color(0xFF2B364A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // Cabeçalho do card central
    _drawText(
      canvas,
      '♥ FREQ. CARDÍACA',
      const Offset(34, 144),
      fontSize: 8.5,
      color: const Color(0xFFFF375F),
      weight: FontWeight.w800,
      letterSpacing: 0.4,
    );
    _drawText(
      canvas,
      'ULTRA',
      const Offset(188, 148),
      fontSize: 8.0,
      color: spec.accent,
      weight: FontWeight.w900,
      letterSpacing: 0.6,
      center: true,
    );
    _drawText(
      canvas,
      'BPM',
      const Offset(56, 194),
      fontSize: 8.0,
      color: Colors.white.withValues(alpha: 0.58),
      weight: FontWeight.w800,
      letterSpacing: 0.6,
      center: true,
    );

    // No preview do app, desenha as barras de telemetria animadas ao vivo
    if (drawLiveOverlay) {
      final phase = now.second % 8;
      const baseHeights = [10, 18, 28, 14, 24, 32, 16, 22, 12, 26, 20, 14];
      for (var i = 0; i < baseHeights.length; i++) {
        final h = baseHeights[(i + phase) % baseHeights.length].toDouble();
        final bx = 104.0 + i * 8.6;
        final isPeak = h >= 26;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(bx, 194 - h, 4.6, h),
            const Radius.circular(2.3),
          ),
          Paint()
            ..color = isPeak ? spec.accent : const Color(0xFFFF375F),
        );
      }
    }

    // 6. 3 Complicações Circulares na base (PASSOS | KCAL | BÚSSOLA)
    const bottomSpecs = [
      (Offset(52, 245), Color(0xFFFF6B00), Color(0xFF2B1506), 'PASSOS', 0.74),
      (Offset(120, 245), Color(0xFFFF2D55), Color(0xFF2B0B14), 'KCAL', 0.64),
    ];
    for (final bs in bottomSpecs) {
      final c = bs.$1;
      canvas.drawCircle(
        c,
        28,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A2230), Color(0xFF0C1018)],
          ).createShader(Rect.fromCircle(center: c, radius: 28)),
      );
      // Trilho 270° do gauge circular
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: 25),
        math.pi * 0.75,
        math.pi * 1.5,
        false,
        Paint()
          ..color = bs.$3
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2
          ..strokeCap = StrokeCap.round,
      );
      // Arco ativo vibrante
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: 25),
        math.pi * 0.75,
        math.pi * 1.5 * bs.$5,
        false,
        Paint()
          ..color = bs.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2
          ..strokeCap = StrokeCap.round,
      );
      _drawText(
        canvas,
        bs.$4,
        Offset(c.dx, c.dy - 12),
        fontSize: 7.2,
        color: Colors.white.withValues(alpha: 0.72),
        weight: FontWeight.w800,
        letterSpacing: 0.4,
        center: true,
      );
    }

    // Complicação Circular Direita: Ícone Workout neon-lima (sem número estático fictício)
    const compC = Offset(188, 245);
    canvas.drawCircle(
      compC,
      28,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF1B2434), Color(0xFF0B0F17)],
        ).createShader(Rect.fromCircle(center: compC, radius: 28)),
    );
    canvas.drawCircle(
      compC,
      27,
      Paint()
        ..color = const Color(0xFF283447)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    _drawRunnerIcon(canvas, compC, scale: 1.05, color: const Color(0xFFB8FF00));

    // 7. Camada de dados dinâmicos no preview do app
    if (drawLiveOverlay) {
      if (spec.showBattery) {
        final batNum = liveBattery != null ? '$liveBattery' : '--';
        final batTp = TextPainter(
          text: TextSpan(
            text: batNum,
            style: const TextStyle(
              color: Color(0xFF30D158),
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
              height: 1.0,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        batTp.paint(canvas, Offset(52 - batTp.width, 36.5 - batTp.height / 2));
      }
      if (spec.showDate) {
        _drawText(
          canvas,
          _weekdayShort,
          const Offset(120, 24),
          fontSize: 15.5,
          color: spec.accent,
          weight: FontWeight.w800,
          center: true,
        );
        _drawText(
          canvas,
          _ddmm,
          const Offset(120, 44),
          fontSize: 15.5,
          color: spec.secondary,
          weight: FontWeight.w800,
          center: true,
        );
      }
      _drawText(
        canvas,
        _hh,
        const Offset(64, 96),
        fontSize: 64,
        color: spec.secondary,
        weight: FontWeight.w900,
        letterSpacing: -2.0,
        center: true,
      );
      _drawText(
        canvas,
        _mm,
        const Offset(152, 96),
        fontSize: 64,
        color: spec.secondary,
        weight: FontWeight.w900,
        letterSpacing: -2.0,
        center: true,
      );
      if (spec.showSeconds) {
        _drawText(
          canvas,
          _ss,
          const Offset(204, 111),
          fontSize: 20,
          color: spec.accent,
          weight: FontWeight.w800,
          center: true,
        );
      }
      if (spec.showHeartRate) {
        _drawText(
          canvas,
          _hrText,
          const Offset(56, 174),
          fontSize: 22,
          color: const Color(0xFFFF375F),
          weight: FontWeight.w900,
          center: true,
        );
      }
      if (spec.showSteps) {
        _drawText(
          canvas,
          _stepsText,
          const Offset(52, 249),
          fontSize: 14,
          color: spec.accent,
          weight: FontWeight.w900,
          center: true,
        );
      }
      if (spec.showCalories) {
        _drawText(
          canvas,
          _calText,
          const Offset(120, 249),
          fontSize: 14,
          color: const Color(0xFFFF2D55),
          weight: FontWeight.w900,
          center: true,
        );
      }
    }
  }

  // 1. WAYFINDER (Apple Watch Ultra)
  void _paintWayfinder(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF020406),
    );
    const c = Offset(120, 147);

    // Base radial metálica do anel de bússola
    canvas.drawCircle(
      c,
      105,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF141B26), Color(0xFF090D14)],
        ).createShader(Rect.fromCircle(center: c, radius: 105)),
    );
    canvas.drawCircle(
      c,
      105,
      Paint()
        ..color = spec.accent.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawCircle(
      c,
      85,
      Paint()
        ..color = const Color(0xFF232C3C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    canvas.drawCircle(
      c,
      62,
      Paint()
        ..color = const Color(0xFF151C28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 60 marcações de graus + ponteiro norte no topo
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30 - math.pi / 2;
      final isQuad = i % 15 == 0;
      final isMajor = i % 5 == 0;
      final r1 = isQuad ? 86.0 : (isMajor ? 89.0 : 95.0);
      const r2 = 102.0;
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * r1, c.dy + math.sin(a) * r1),
        Offset(c.dx + math.cos(a) * r2, c.dy + math.sin(a) * r2),
        Paint()
          ..color = isQuad
              ? spec.accent
              : (isMajor
                  ? Colors.white.withValues(alpha: 0.9)
                  : spec.accent.withValues(alpha: 0.42))
          ..strokeWidth = isQuad ? 2.8 : (isMajor ? 2.0 : 1.0),
      );
    }

    // Triângulo norte no topo do anel
    final northTri = Path()
      ..moveTo(120, 44)
      ..lineTo(115, 53)
      ..lineTo(125, 53)
      ..close();
    canvas.drawPath(northTri, Paint()..color = spec.accent);

    // Cardeais
    _drawText(canvas, 'N', const Offset(120, 70),
        fontSize: 13, color: spec.accent, weight: FontWeight.w900, center: true);
    _drawText(canvas, 'S', const Offset(120, 224),
        fontSize: 12, color: Colors.white70, weight: FontWeight.w700, center: true);
    _drawText(canvas, 'E', const Offset(195, 147),
        fontSize: 12, color: Colors.white70, weight: FontWeight.w700, center: true);
    _drawText(canvas, 'W', const Offset(45, 147),
        fontSize: 12, color: Colors.white70, weight: FontWeight.w700, center: true);

    // 4 sub-complicações nos cantos arredondados com anel de progresso sutil
    const corners = [
      (Offset(32, 27), Color(0xFFFF6B00)),
      (Offset(208, 27), Color(0xFF22C55E)),
      (Offset(32, 267), Color(0xFF38BDF8)),
      (Offset(208, 267), Color(0xFFF43F5E)),
    ];
    for (final corner in corners) {
      canvas.drawCircle(corner.$1, 21, Paint()..color = const Color(0xFF101620));
      canvas.drawCircle(
        corner.$1,
        21,
        Paint()
          ..color = corner.$2.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    if (drawLiveOverlay) {
      if (spec.showDate) {
        _drawText(canvas, _ddmm, const Offset(32, 27),
            fontSize: 10, color: spec.accent, weight: FontWeight.w800, center: true);
      }
      if (spec.showBattery) {
        _drawText(canvas, _batText, const Offset(208, 27),
            fontSize: 10, color: const Color(0xFF22C55E), weight: FontWeight.w800, center: true);
      }
      if (spec.showSteps) {
        _drawText(canvas, _stepsText, const Offset(32, 267),
            fontSize: 9.2, color: Colors.white, weight: FontWeight.w700, center: true);
      }
      if (spec.showHeartRate) {
        _drawText(canvas, _hrText, const Offset(208, 267),
            fontSize: 11, color: const Color(0xFFF43F5E), weight: FontWeight.w800, center: true);
      }
      _drawAnalogHands(canvas, c, 94,
          mainColor: spec.secondary, secColor: spec.accent, hollowTips: true);
    }
  }

  // 2. MODULAR ULTRA (Apple Watch Ultra Digital — OLED HD com profundidade)
  void _paintModularUltra(Canvas canvas) {
    // Fundo preto puro OLED (#000000) com halo ambiental suave na cor de destaque
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF000000),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.08),
          radius: 0.72,
          colors: [
            spec.accent.withValues(alpha: 0.12),
            spec.accent.withValues(alpha: 0.03),
            const Color(0xFF000000),
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(const Rect.fromLTWH(0, 0, 240, 294)),
    );

    // Sem moldura externa azulada: fundo preto puro edge-to-edge acompanha
    // naturalmente a curvatura física maior da tela do Ultra5 (240x294).

    // Escalas laterais de altitude/profundidade alinhadas à grade de pixels (y=66..192)
    for (var y = 66.0; y <= 192; y += 7) {
      final isMajor = ((y - 66) % 21) == 0;
      if (isMajor) {
        canvas.drawLine(
          Offset(12, y),
          Offset(22, y),
          Paint()
            ..color = spec.accent.withValues(alpha: 0.32)
            ..strokeWidth = 4.2
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
        );
      }
      canvas.drawLine(
        Offset(12, y),
        Offset(isMajor ? 22 : 17, y),
        Paint()
          ..color = isMajor
              ? spec.accent.withValues(alpha: 0.95)
              : const Color(0xFF2F3C50)
          ..strokeWidth = isMajor ? 2.0 : 1.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(228, y),
        Offset(isMajor ? 221 : 224, y),
        Paint()
          ..color = isMajor
              ? const Color(0xFFE2E8F0).withValues(alpha: 0.55)
              : const Color(0xFF232D3D)
          ..strokeWidth = isMajor ? 1.5 : 1.1
          ..strokeCap = StrokeCap.round,
      );
    }

    // Cápsula superior (Data + Bateria) com gradiente metálico, brilho especular e borda luminosa
    const topRect = Rect.fromLTWH(18, 16, 204, 34);
    final topBar = RRect.fromRectAndRadius(topRect, const Radius.circular(12));
    canvas.drawRRect(
      topBar,
      Paint()
        ..color = spec.accent.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawRRect(
      topBar,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1D2738), Color(0xFF111824), Color(0xFF0B1018)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(topRect),
    );
    // Highlight especular fino no topo interno da cápsula
    canvas.save();
    canvas.clipRRect(topBar);
    canvas.drawLine(
      const Offset(26, 17.2),
      const Offset(214, 17.2),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(const Rect.fromLTWH(26, 16, 188, 2))
        ..strokeWidth = 1.0,
    );
    canvas.restore();
    canvas.drawRRect(
      topBar,
      Paint()
        ..color = spec.accent.withValues(alpha: 0.68)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    if (spec.showBattery) {
      // Símbolo '%' fixo em verde (16px ExtraBold, colado ao número da bateria)
      _drawText(
        canvas,
        '%',
        const Offset(204.5, 34.7),
        fontSize: 16,
        color: const Color(0xFF22C55E),
        weight: FontWeight.w800,
        center: true,
        shadows: [
          Shadow(
            color: const Color(0xFF22C55E).withValues(alpha: 0.28),
            blurRadius: 4,
          ),
        ],
      );
    }

    // 3 módulos na base (Passos, BPM, Kcal) com profundidade, borda 2px sólida e highlight superior
    const moduleLabels = ['PASSOS', 'BPM', 'KCAL'];
    final moduleAccents = [
      spec.accent,
      const Color(0xFFFF383C),
      const Color(0xFFFFCC00),
    ];
    for (var i = 0; i < 3; i++) {
      final x = 16.0 + i * 71.0;
      final cardRect = Rect.fromLTWH(x, 214, 65, 62);
      final r = RRect.fromRectAndRadius(cardRect, const Radius.circular(15));
      final accent = moduleAccents[i];

      // Aura discreta externa na cor da métrica
      canvas.drawRRect(
        r,
        Paint()
          ..color = accent.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
      );
      // Superfície com gradiente vertical de profundidade
      canvas.drawRRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1D2638), Color(0xFF101622), Color(0xFF0A0F17)],
            stops: [0.0, 0.55, 1.0],
          ).createShader(cardRect),
      );
      // Reflexo interno suave na base do card + brilho fino de vidro no topo
      canvas.save();
      canvas.clipRRect(r);
      canvas.drawRect(
        cardRect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, 0.85),
            radius: 0.95,
            colors: [
              accent.withValues(alpha: 0.16),
              accent.withValues(alpha: 0.0),
            ],
          ).createShader(cardRect),
      );
      canvas.drawLine(
        Offset(x + 12, 215.2),
        Offset(x + 53, 215.2),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.12)
          ..strokeWidth = 1.0,
      );
      canvas.restore();
      // Contorno nítido (border 2px sólido conforme Figma)
      canvas.drawRRect(
        r,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      // Rótulo fixo nítido gravado no fundo lossless
      _drawText(
        canvas,
        moduleLabels[i],
        Offset(x + 32.5, 227),
        fontSize: 8.0,
        color: Colors.white.withValues(alpha: 0.52),
        weight: FontWeight.w700,
        letterSpacing: 0.6,
        center: true,
      );
    }

    if (drawLiveOverlay) {
      if (spec.showDate) {
        _drawText(
          canvas,
          _weekdayShort,
          const Offset(25, 26),
          fontSize: 20,
          color: spec.accent,
          weight: FontWeight.w800,
        );
        _drawText(
          canvas,
          _ddmm,
          const Offset(82, 30.5),
          fontSize: 15,
          color: spec.secondary,
          weight: FontWeight.w800,
        );
      }
      if (spec.showBattery) {
        final batNum = liveBattery != null ? '$liveBattery' : '--';
        final batTp = TextPainter(
          text: TextSpan(
            text: batNum,
            style: const TextStyle(
              color: Color(0xFF22C55E),
              fontSize: 16,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
              height: 1.0,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        batTp.paint(canvas, Offset(198 - batTp.width, 35 - batTp.height / 2));
      }
      _drawText(canvas, _hh, const Offset(119.5, 93.5),
          fontSize: 80,
          color: spec.accent,
          weight: FontWeight.w900,
          letterSpacing: -2.5,
          center: true,
          shadows: [
            Shadow(
              color: spec.accent.withValues(alpha: 0.30),
              blurRadius: 10,
            ),
          ]);
      _drawText(canvas, _mm, const Offset(120.5, 163),
          fontSize: 80,
          color: spec.secondary,
          weight: FontWeight.w800,
          letterSpacing: -2.5,
          center: true,
          shadows: [
            Shadow(
              color: Colors.black.withValues(alpha: 0.55),
              offset: const Offset(0, 2),
              blurRadius: 6,
            ),
          ]);
      if (spec.showSeconds) {
        _drawText(canvas, _ss, const Offset(185.5, 178),
            fontSize: 30, color: spec.accent, weight: FontWeight.w700, center: true);
      }
      if (spec.showSteps) {
        _drawText(canvas, _stepsText, const Offset(48.5, 252),
            fontSize: 18, color: spec.accent, weight: FontWeight.w900, center: true);
      }
      if (spec.showHeartRate) {
        _drawText(canvas, _hrText, const Offset(119.5, 252),
            fontSize: 18, color: const Color(0xFFFF383C), weight: FontWeight.w900, center: true);
      }
      if (spec.showCalories) {
        _drawText(canvas, _calText, const Offset(190.5, 251),
            fontSize: 18, color: const Color(0xFFFACC15), weight: FontWeight.w900, center: true);
      }
    }
  }

  // 3. CALIFORNIA (watchOS Clássico Roman + Arabic com sunburst azul-noite)
  void _paintCalifornia(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.15),
          radius: 0.95,
          colors: [Color(0xFF1A2844), Color(0xFF0C1322), Color(0xFF060911)],
        ).createShader(const Rect.fromLTWH(0, 0, 240, 294)),
    );
    const c = Offset(120, 147);

    // Moldura sutil interna de relógio de pulso clássico
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(10, 10, 220, 274),
        const Radius.circular(32),
      ),
      Paint()
        ..color = spec.accent.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // 60 micro-traços de minuto na elipse externa
    for (var i = 0; i < 60; i++) {
      if (i % 5 == 0) continue;
      final a = i * math.pi / 30 - math.pi / 2;
      canvas.drawCircle(
        Offset(c.dx + math.cos(a) * 102, c.dy + math.sin(a) * 127),
        1.0,
        Paint()..color = const Color(0xFFEAE3D2).withValues(alpha: 0.35),
      );
    }

    // Marcadores California autênticos: triângulo às 12h, romanos em cima, arábicos embaixo, batons às 3h e 9h
    const labels = [
      '', 'I', 'II', '', '4', '5', '6', '7', '8', '', 'X', 'XI'
    ];
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6 - math.pi / 2;
      final p = Offset(c.dx + math.cos(a) * 86, c.dy + math.sin(a) * 110);
      if (i == 0) {
        // Triângulo invertido às 12h
        final tri = Path()
          ..moveTo(p.dx - 8, p.dy - 7)
          ..lineTo(p.dx + 8, p.dy - 7)
          ..lineTo(p.dx, p.dy + 9)
          ..close();
        canvas.drawPath(tri, Paint()..color = spec.accent);
      } else if (i == 3 || i == 9) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: p, width: 16, height: 4.5),
            const Radius.circular(2),
          ),
          Paint()..color = const Color(0xFFEAE3D2),
        );
      } else {
        _drawText(
          canvas,
          labels[i],
          p,
          fontSize: 20,
          color: const Color(0xFFF3ECDD),
          weight: FontWeight.w600,
          center: true,
        );
      }
    }

    // Janela de data elegante às 12h interna
    if (spec.showDate) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(120, 96), width: 54, height: 22),
          const Radius.circular(6),
        ),
        Paint()..color = const Color(0xFF0A101C),
      );
    }

    if (drawLiveOverlay) {
      if (spec.showDate) {
        _drawText(canvas, _ddmm, const Offset(120, 96),
            fontSize: 11.5, color: spec.accent, weight: FontWeight.w700, center: true);
      }
      if (spec.showBattery) {
        _drawText(canvas, _batText, const Offset(120, 198),
            fontSize: 11, color: Colors.white60, center: true);
      }
      _drawAnalogHands(canvas, c, 92,
          mainColor: const Color(0xFFF8F4EA), secColor: spec.accent, dressStyle: true);
    }
  }

  // 4. CHRONOGRAPH PRO (Taquímetro numerado + 3 subdials com micro-ponteiros)
  void _paintChronograph(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF05070B),
    );
    const c = Offset(120, 147);

    // Anel externo taquímetro metálico
    canvas.drawCircle(
      c,
      110,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF151C28), Color(0xFF0B0F17)],
        ).createShader(Rect.fromCircle(center: c, radius: 110)),
    );
    canvas.drawCircle(
      c,
      110,
      Paint()
        ..color = const Color(0xFF334155)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(
      c,
      93,
      Paint()
        ..color = const Color(0xFF202A3A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30 - math.pi / 2;
      final major = i % 5 == 0;
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * (major ? 94 : 101),
            c.dy + math.sin(a) * (major ? 94 : 101)),
        Offset(c.dx + math.cos(a) * 108, c.dy + math.sin(a) * 108),
        Paint()
          ..color = i == 0
              ? spec.accent
              : (major ? Colors.white.withValues(alpha: 0.9) : Colors.white30)
          ..strokeWidth = major ? 2.0 : 1.0,
      );
    }

    // Rótulos de escala taquimétrica
    const tachy = [
      (0, '60'),
      (15, '90'),
      (30, '120'),
      (45, '240'),
    ];
    for (final t in tachy) {
      final a = t.$1 * math.pi / 30 - math.pi / 2;
      _drawText(
        canvas,
        t.$2,
        Offset(c.dx + math.cos(a) * 82, c.dy + math.sin(a) * 82),
        fontSize: 9,
        color: t.$1 == 0 ? spec.accent : Colors.white60,
        weight: FontWeight.w700,
        center: true,
      );
    }

    // 3 subdials em baixo relevo (9h Passos, 3h BPM, 6h Bateria)
    const subCenters = [
      (Offset(74, 147), 'STP'),
      (Offset(166, 147), 'BPM'),
      (Offset(120, 198), 'BAT'),
    ];
    for (final sub in subCenters) {
      canvas.drawCircle(sub.$1, 25, Paint()..color = const Color(0xFF06090F));
      canvas.drawCircle(
        sub.$1,
        25,
        Paint()
          ..color = const Color(0xFF2B364A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      for (var k = 0; k < 12; k++) {
        final a = k * math.pi / 6;
        canvas.drawLine(
          Offset(sub.$1.dx + math.cos(a) * 19, sub.$1.dy + math.sin(a) * 19),
          Offset(sub.$1.dx + math.cos(a) * 23, sub.$1.dy + math.sin(a) * 23),
          Paint()
            ..color = Colors.white24
            ..strokeWidth = 1.0,
        );
      }
      _drawText(canvas, sub.$2, Offset(sub.$1.dx, sub.$1.dy - 11),
          fontSize: 6.8, color: Colors.white38, weight: FontWeight.w700, center: true);
    }

    if (drawLiveOverlay) {
      if (spec.showSteps) {
        _drawText(canvas, _stepsText, const Offset(74, 152),
            fontSize: 9.2, color: Colors.white, center: true);
      }
      if (spec.showHeartRate) {
        _drawText(canvas, _hrText, const Offset(166, 152),
            fontSize: 11, color: spec.accent, weight: FontWeight.w800, center: true);
      }
      if (spec.showBattery) {
        _drawText(canvas, _batText, const Offset(120, 203),
            fontSize: 9.8, color: const Color(0xFF22C55E), weight: FontWeight.w700, center: true);
      }
      if (spec.showDate) {
        _drawText(canvas, _ddmm, const Offset(120, 102),
            fontSize: 10.5, color: Colors.white70, center: true);
      }
      _drawAnalogHands(canvas, c, 94,
          mainColor: Colors.white, secColor: spec.accent, hollowTips: true);
    }
  }

  // 5. MERIDIAN (Preto OLED minimalista absoluto)
  void _paintMeridian(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF000000),
    );
    const c = Offset(120, 147);
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30 - math.pi / 2;
      final isQuad = i % 15 == 0;
      final isHour = i % 5 == 0;
      final rx1 = isQuad ? 80.0 : (isHour ? 86.0 : 95.0);
      final ry1 = isQuad ? 104.0 : (isHour ? 112.0 : 122.0);
      const rx2 = 102.0;
      const ry2 = 130.0;
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * rx1, c.dy + math.sin(a) * ry1),
        Offset(c.dx + math.cos(a) * rx2, c.dy + math.sin(a) * ry2),
        Paint()
          ..color = isQuad
              ? Colors.white
              : (isHour ? Colors.white.withValues(alpha: 0.85) : Colors.white24)
          ..strokeWidth = isQuad ? 3.8 : (isHour ? 2.5 : 1.0)
          ..strokeCap = StrokeCap.round,
      );
    }
    if (drawLiveOverlay) {
      if (spec.showDate) {
        _drawText(canvas, '$_weekdayShort $_ddmm', const Offset(120, 92),
            fontSize: 11.5, color: Colors.white70, weight: FontWeight.w600, center: true);
      }
      if (spec.showHeartRate) {
        _drawText(canvas, '♥ $_hrText', const Offset(120, 204),
            fontSize: 11.5, color: const Color(0xFFF43F5E), weight: FontWeight.w700, center: true);
      }
      _drawAnalogHands(canvas, c, 94,
          mainColor: Colors.white, secColor: spec.accent, dressStyle: true);
    }
  }

  // 6. METROPOLITAN (Relógio social clássico com trilho ferroviário)
  void _paintMetropolitan(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment.center,
          radius: 0.88,
          colors: [Color(0xFF1D222B), Color(0xFF0E1117), Color(0xFF07090D)],
        ).createShader(const Rect.fromLTWH(0, 0, 240, 294)),
    );
    const c = Offset(120, 147);

    // Duplo trilho ferroviário circular
    canvas.drawCircle(
      c,
      102,
      Paint()
        ..color = spec.accent.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    canvas.drawCircle(
      c,
      95,
      Paint()
        ..color = spec.accent.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30 - math.pi / 2;
      final isHour = i % 5 == 0;
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * 95, c.dy + math.sin(a) * 95),
        Offset(c.dx + math.cos(a) * 102, c.dy + math.sin(a) * 102),
        Paint()
          ..color = isHour ? spec.accent : Colors.white24
          ..strokeWidth = isHour ? 2.0 : 0.9,
      );
    }

    // Algarismos 12, 3, 6, 9 alongados
    _drawText(canvas, '12', const Offset(120, 74),
        fontSize: 22, color: const Color(0xFFF3ECE1), weight: FontWeight.w300, center: true);
    _drawText(canvas, '3', const Offset(192, 147),
        fontSize: 22, color: const Color(0xFFF3ECE1), weight: FontWeight.w300, center: true);
    _drawText(canvas, '6', const Offset(120, 220),
        fontSize: 22, color: const Color(0xFFF3ECE1), weight: FontWeight.w300, center: true);
    _drawText(canvas, '9', const Offset(48, 147),
        fontSize: 22, color: const Color(0xFFF3ECE1), weight: FontWeight.w300, center: true);

    if (drawLiveOverlay) {
      if (spec.showDate) {
        _drawText(canvas, _ddmm, const Offset(120, 108),
            fontSize: 10.5, color: spec.accent, weight: FontWeight.w600, center: true);
      }
      if (spec.showBattery) {
        _drawText(canvas, _batText, const Offset(120, 186),
            fontSize: 10, color: Colors.white54, center: true);
      }
      _drawAnalogHands(canvas, c, 90,
          mainColor: const Color(0xFFF8F4EA), secColor: spec.accent, dressStyle: true);
    }
  }

  // 7. FLUX (watchOS 11 — horizonte dinâmico + tipografia monumental)
  void _paintFlux(Canvas canvas) {
    final splitY = drawLiveOverlay
        ? (265.0 - (now.second / 60.0) * 230.0)
        : 152.0;

    // Parte superior escura com tom secundário sutil
    canvas.drawRect(
      Rect.fromLTWH(0, 0, 240, splitY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF0A0F1C),
            spec.secondary.withValues(alpha: 0.30),
          ],
        ).createShader(Rect.fromLTWH(0, 0, 240, splitY.clamp(1, 294))),
    );

    // Onda/bloco de preenchimento vivo na parte inferior
    canvas.drawRect(
      Rect.fromLTWH(0, splitY, 240, 294 - splitY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            spec.accent,
            Color.lerp(spec.accent, spec.secondary, 0.45)!,
          ],
        ).createShader(Rect.fromLTWH(0, splitY, 240, (294 - splitY).clamp(1, 294))),
    );

    // Linha luminosa nítida na transição
    canvas.drawLine(
      Offset(0, splitY),
      Offset(240, splitY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 1.5,
    );

    if (drawLiveOverlay) {
      _drawText(canvas, _hh, const Offset(120, 92),
          fontSize: 112,
          color: Colors.white.withValues(alpha: 0.96),
          weight: FontWeight.w900,
          letterSpacing: -5,
          center: true);
      _drawText(canvas, _mm, const Offset(120, 204),
          fontSize: 112,
          color: Colors.white.withValues(alpha: 0.94),
          weight: FontWeight.w900,
          letterSpacing: -5,
          center: true);
      if (spec.showDate) {
        _drawText(canvas, _ddmm, const Offset(20, 16),
            fontSize: 12, color: Colors.white, weight: FontWeight.w700);
      }
      if (spec.showBattery) {
        _drawText(canvas, _batText, const Offset(186, 16),
            fontSize: 12, color: Colors.white, weight: FontWeight.w700);
      }
    }
  }

  // 8. SOLAR DIAL (Horizonte astronômico ao vivo)
  void _paintSolar(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF060E22),
            Color(0xFF102A57),
            Color(0xFF285894),
            Color(0xFFCF7621),
            Color(0xFF1B192C),
            Color(0xFF06080E),
          ],
          stops: [0.0, 0.25, 0.44, 0.56, 0.68, 1.0],
        ).createShader(const Rect.fromLTWH(0, 0, 240, 294)),
    );

    // Estrelas discretas no zênite
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.45);
    const stars = [
      Offset(38, 38),
      Offset(74, 26),
      Offset(118, 42),
      Offset(162, 30),
      Offset(204, 48),
      Offset(56, 62),
      Offset(186, 68),
    ];
    for (final st in stars) {
      canvas.drawCircle(st, 1.2, starPaint);
    }

    // Linha do horizonte
    canvas.drawLine(
      const Offset(14, 164),
      const Offset(226, 164),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = 1.2,
    );

    // Arco solar 24h
    const arcRect = Rect.fromLTWH(22, 88, 196, 152);
    canvas.drawArc(
      arcRect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = spec.accent.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    // Posição solar real baseada na hora atual
    final sunFrac = ((now.hour + now.minute / 60.0) / 24.0).clamp(0.08, 0.92);
    final sunAng = math.pi + sunFrac * math.pi;
    final sunPos = Offset(
      120 + math.cos(sunAng) * 98,
      164 + math.sin(sunAng) * 76,
    );
    canvas.drawCircle(
      sunPos,
      20,
      Paint()
        ..color = spec.accent.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(sunPos, 8.5, Paint()..color = spec.accent);
    canvas.drawCircle(sunPos, 4.5, Paint()..color = Colors.white);

    if (drawLiveOverlay) {
      _drawText(canvas, '$_hh:$_mm', const Offset(120, 224),
          fontSize: 52,
          color: Colors.white,
          weight: FontWeight.w700,
          letterSpacing: -1.5,
          center: true);
      if (spec.showDate) {
        _drawText(canvas, '$_weekdayShort $_ddmm', const Offset(18, 18),
            fontSize: 11.5, color: Colors.white70, weight: FontWeight.w600);
      }
      if (spec.showBattery) {
        _drawText(canvas, _batText, const Offset(188, 18),
            fontSize: 11.5, color: const Color(0xFF4ADE80), weight: FontWeight.w700);
      }
    }
  }

  // 9. NUMERALS DUO (Dois tons em escala monumental)
  void _paintNumeralsDuo(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF04060A),
    );
    // Glow radial sutil atrás dos dois blocos
    canvas.drawCircle(
      const Offset(120, 92),
      92,
      Paint()
        ..color = spec.accent.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
    );
    canvas.drawCircle(
      const Offset(120, 206),
      92,
      Paint()
        ..color = spec.secondary.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
    );
    if (drawLiveOverlay) {
      _drawText(canvas, _hh, const Offset(120, 96),
          fontSize: 114,
          color: spec.accent,
          weight: FontWeight.w900,
          letterSpacing: -5,
          center: true);
      _drawText(canvas, _mm, const Offset(120, 206),
          fontSize: 114,
          color: spec.secondary,
          weight: FontWeight.w900,
          letterSpacing: -5,
          center: true);
      if (spec.showBattery) {
        _drawText(canvas, _batText, const Offset(120, 20),
            fontSize: 11.5, color: Colors.white60, weight: FontWeight.w700, center: true);
      }
    }
  }

  // 10. NIKE VOLT DIGITAL (watchOS Nike)
  void _paintNikeDigital(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF040506),
    );
    // Padrão perfurado sutil de pulseira esportiva
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.045);
    for (var y = 18.0; y < 280; y += 16) {
      for (var x = 18.0; x < 228; x += 16) {
        canvas.drawCircle(Offset(x, y), 1.6, dotPaint);
      }
    }
    // Barra lateral cinética Volt
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(12, 64, 5, 134),
        const Radius.circular(3),
      ),
      Paint()..color = spec.accent,
    );
    // Faixa inferior esportiva
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 224, 208, 52),
        const Radius.circular(14),
      ),
      Paint()..color = const Color(0xFF101318),
    );

    if (drawLiveOverlay) {
      if (spec.showDate) {
        _drawText(canvas, '$_weekdayShort $_ddmm', const Offset(20, 20),
            fontSize: 12, color: spec.accent, weight: FontWeight.w800);
      }
      if (spec.showBattery) {
        _drawText(canvas, _batText, const Offset(186, 20),
            fontSize: 12, color: Colors.white70, weight: FontWeight.w700);
      }
      _drawText(canvas, _hh, const Offset(122, 96),
          fontSize: 74,
          color: spec.accent,
          weight: FontWeight.w900,
          fontStyle: FontStyle.italic,
          letterSpacing: -3,
          center: true);
      _drawText(canvas, _mm, const Offset(128, 166),
          fontSize: 74,
          color: spec.secondary,
          weight: FontWeight.w900,
          fontStyle: FontStyle.italic,
          letterSpacing: -3,
          center: true);
      if (spec.showSeconds) {
        _drawText(canvas, _ss, const Offset(200, 178),
            fontSize: 18,
            color: spec.accent,
            weight: FontWeight.w800,
            fontStyle: FontStyle.italic,
            center: true);
      }
      _drawText(canvas, 'PASSOS', const Offset(68, 238),
          fontSize: 8.5, color: Colors.white54, weight: FontWeight.w700, center: true);
      _drawText(canvas, _stepsText, const Offset(68, 257),
          fontSize: 15, color: spec.accent, weight: FontWeight.w900, center: true);
      _drawText(canvas, 'BPM', const Offset(172, 238),
          fontSize: 8.5, color: Colors.white54, weight: FontWeight.w700, center: true);
      _drawText(canvas, _hrText, const Offset(172, 257),
          fontSize: 15, color: Colors.white, weight: FontWeight.w900, center: true);
    }
  }

  // 11. ATIVIDADE DIGITAL (Anéis de Movimento OLED HD — layout limpo original com força de cor/tipografia HD)
  void _paintActivityDigital(Canvas canvas) {
    // Fundo preto puro OLED (#000000) com halo ambiental suave atrás dos anéis
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF000000),
    );
    const ringCenter = Offset(64, 122);
    canvas.drawCircle(
      ringCenter,
      68,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFF383C).withValues(alpha: 0.14),
            spec.accent.withValues(alpha: 0.06),
            const Color(0xFF000000),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: ringCenter, radius: 68)),
    );

    // Topo limpo sem card (apenas o '%' fixo colado ao número da bateria)
    if (spec.showBattery) {
      _drawText(
        canvas,
        '%',
        const Offset(214, 27),
        fontSize: 16,
        color: const Color(0xFF22C55E),
        weight: FontWeight.w800,
        center: true,
        shadows: [
          Shadow(
            color: const Color(0xFF22C55E).withValues(alpha: 0.28),
            blurRadius: 4,
          ),
        ],
      );
    }

    // 3 Anéis de Atividade HD: mostram APENAS dados reais (Kcal, Passos, BPM).
    // Quando zerado/desconectado ou no fundo estático do .bin, exibe o trilho
    // escuro de alto contraste + ponto inicial luminoso às 12h (sem dado falso).
    final moveFrac = (drawLiveOverlay && liveCal != null && liveCal! > 0)
        ? (liveCal! / 500.0).clamp(0.06, 1.0)
        : 0.0;
    final stepsFrac =
        (drawLiveOverlay && liveSteps != null && liveSteps! > 0 && stepGoal > 0)
            ? (liveSteps! / stepGoal).clamp(0.06, 1.0)
            : 0.0;
    final hrFrac = (drawLiveOverlay && liveHr != null && liveHr! > 0)
        ? (liveHr! / 180.0).clamp(0.06, 1.0)
        : 0.0;

    final rings = <(double r, Color start, Color end, Color track, double frac)>[
      (46, const Color(0xFFFF2D55), const Color(0xFFFF5E3A), const Color(0xFF2B0B12), moveFrac),
      (34, const Color(0xFFA3E635), const Color(0xFF4ADE80), const Color(0xFF16260B), stepsFrac),
      (22, const Color(0xFF06B6D4), const Color(0xFF38BDF8), const Color(0xFF08242C), hrFrac),
    ];

    for (final ring in rings) {
      final rect = Rect.fromCircle(center: ringCenter, radius: ring.$1);
      canvas.drawCircle(
        ringCenter,
        ring.$1,
        Paint()
          ..color = ring.$4
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9.2,
      );
      canvas.drawCircle(
        ringCenter,
        ring.$1,
        Paint()
          ..color = ring.$2.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9.2,
      );

      if (ring.$5 > 0) {
        final sweep = 2 * math.pi * ring.$5.clamp(0.06, 0.98);
        canvas.drawArc(
          rect,
          -math.pi / 2,
          sweep,
          false,
          Paint()
            ..color = ring.$2.withValues(alpha: 0.30)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 11.5
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
        );
        canvas.drawArc(
          rect,
          -math.pi / 2,
          sweep,
          false,
          Paint()
            ..shader = SweepGradient(
              startAngle: -math.pi / 2,
              endAngle: 1.5 * math.pi,
              colors: [ring.$2, ring.$3, ring.$2],
              transform: const GradientRotation(-math.pi / 2),
            ).createShader(rect)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9.0
            ..strokeCap = StrokeCap.round,
        );

        final endAngle = -math.pi / 2 + sweep;
        final tip = Offset(
          ringCenter.dx + math.cos(endAngle) * ring.$1,
          ringCenter.dy + math.sin(endAngle) * ring.$1,
        );
        canvas.drawCircle(
          tip,
          3.0,
          Paint()..color = Colors.white.withValues(alpha: 0.85),
        );
      } else {
        // Sem dado/zerado: apenas ponto inicial nítido às 12h no trilho
        final startDot = Offset(ringCenter.dx, ringCenter.dy - ring.$1);
        canvas.drawCircle(
          startDot,
          5.6,
          Paint()
            ..color = ring.$2.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
        );
        canvas.drawCircle(startDot, 4.4, Paint()..color = ring.$2);
        canvas.drawCircle(
          startDot,
          1.8,
          Paint()..color = Colors.white.withValues(alpha: 0.85),
        );
      }
    }

    canvas.drawCircle(ringCenter, 10, Paint()..color = const Color(0xFF05080D));

    // Barra divisória limpa separando o meio da seção inferior de métricas
    canvas.drawLine(
      const Offset(18, 198),
      const Offset(222, 198),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.05),
            const Color(0xFF475569).withValues(alpha: 0.75),
            Colors.white.withValues(alpha: 0.05),
          ],
        ).createShader(const Rect.fromLTWH(18, 197, 204, 2))
        ..strokeWidth = 1.6,
    );

    // Rótulos limpos, maiores e centralizados abaixo dos valores (sem cards)
    _drawText(canvas, 'PASSOS', const Offset(48, 250),
        fontSize: 11.0,
        color: Colors.white.withValues(alpha: 0.85),
        weight: FontWeight.w800,
        letterSpacing: 0.6,
        center: true);
    _drawText(canvas, 'KCAL', const Offset(120, 250),
        fontSize: 11.0,
        color: Colors.white.withValues(alpha: 0.85),
        weight: FontWeight.w800,
        letterSpacing: 0.6,
        center: true);
    _drawText(canvas, 'BPM', const Offset(192, 250),
        fontSize: 11.0,
        color: Colors.white.withValues(alpha: 0.85),
        weight: FontWeight.w800,
        letterSpacing: 0.6,
        center: true);

    if (drawLiveOverlay) {
      if (spec.showDate) {
        _drawText(
          canvas,
          _ddmm,
          const Offset(20, 20),
          fontSize: 16,
          color: spec.secondary,
          weight: FontWeight.w800,
        );
      }
      if (spec.showBattery) {
        final batNum = liveBattery != null ? '$liveBattery' : '--';
        final batTp = TextPainter(
          text: TextSpan(
            text: batNum,
            style: const TextStyle(
              color: Color(0xFF22C55E),
              fontSize: 16,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
              height: 1.0,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        batTp.paint(canvas, Offset(207 - batTp.width, 27 - batTp.height / 2));
      }
      _drawText(
        canvas,
        _hh,
        const Offset(164, 90),
        fontSize: 64,
        color: spec.accent,
        weight: FontWeight.w900,
        letterSpacing: -2.0,
        center: true,
        shadows: [
          Shadow(
            color: spec.accent.withValues(alpha: 0.30),
            blurRadius: 10,
          ),
        ],
      );
      _drawText(
        canvas,
        _mm,
        const Offset(164, 150),
        fontSize: 64,
        color: spec.secondary,
        weight: FontWeight.w800,
        letterSpacing: -2.0,
        center: true,
        shadows: [
          Shadow(
            color: Colors.black.withValues(alpha: 0.55),
            offset: const Offset(0, 2),
            blurRadius: 6,
          ),
        ],
      );
      if (spec.showSeconds) {
        _drawText(
          canvas,
          _ss,
          const Offset(218, 164),
          fontSize: 22,
          color: spec.accent,
          weight: FontWeight.w800,
          center: true,
        );
      }
      if (spec.showSteps) {
        _drawText(canvas, _stepsText, const Offset(48, 224),
            fontSize: 18, color: spec.accent, weight: FontWeight.w900, center: true);
      }
      if (spec.showCalories) {
        _drawText(canvas, _calText, const Offset(120, 224),
            fontSize: 18, color: const Color(0xFFFF383C), weight: FontWeight.w900, center: true);
      }
      if (spec.showHeartRate) {
        _drawText(canvas, _hrText, const Offset(192, 224),
            fontSize: 18, color: const Color(0xFF22D3EE), weight: FontWeight.w900, center: true);
      }
    }
  }

  // 12. GARMIN FENIX TACTICAL
  void _paintGarminTactical(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF060907),
    );
    // Régua tática superior
    for (var x = 18.0; x <= 222; x += 10) {
      final tall = ((x - 18) % 30) == 0;
      canvas.drawLine(
        Offset(x, 12),
        Offset(x, tall ? 24 : 18),
        Paint()
          ..color = tall ? spec.accent : const Color(0xFF334538)
          ..strokeWidth = 2,
      );
    }
    canvas.drawLine(
      const Offset(14, 58),
      const Offset(226, 58),
      Paint()
        ..color = spec.accent
        ..strokeWidth = 2,
    );
    canvas.drawLine(
      const Offset(14, 198),
      const Offset(226, 198),
      Paint()
        ..color = const Color(0xFF28372E)
        ..strokeWidth = 2,
    );
    canvas.drawLine(
      const Offset(120, 204),
      const Offset(120, 276),
      Paint()
        ..color = const Color(0xFF28372E)
        ..strokeWidth = 1.5,
    );

    _drawText(canvas, 'PASSOS', const Offset(66, 218),
        fontSize: 8.5, color: Colors.white54, monospace: true, center: true);
    _drawText(canvas, 'FC • KCAL', const Offset(174, 218),
        fontSize: 8.5, color: Colors.white54, monospace: true, center: true);

    if (drawLiveOverlay) {
      if (spec.showDate) {
        _drawText(canvas, '$_weekdayShort $_ddmm', const Offset(16, 35),
            fontSize: 11.5, color: spec.accent, monospace: true);
      }
      if (spec.showBattery) {
        _drawText(canvas, 'BAT $_batText', const Offset(146, 35),
            fontSize: 11.5, color: Colors.white70, monospace: true);
      }
      _drawText(canvas, '$_hh:$_mm', const Offset(102, 128),
          fontSize: 54,
          color: Colors.white,
          weight: FontWeight.w800,
          monospace: true,
          center: true);
      if (spec.showSeconds) {
        _drawText(canvas, _ss, const Offset(206, 138),
            fontSize: 19, color: spec.accent, monospace: true, center: true);
      }
      _drawText(canvas, _stepsText, const Offset(66, 246),
          fontSize: 17, color: spec.accent, monospace: true, center: true);
      _drawText(canvas, '$_hrText • $_calText', const Offset(174, 246),
          fontSize: 13.5, color: Colors.white, monospace: true, center: true);
    }
  }

  // 13. CASIO G-SHOCK DW-5600 RETRO LCD
  void _paintGShock(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF0E100D),
    );
    // Moldura octogonal externa
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8, 8, 224, 278),
        const Radius.circular(20),
      ),
      Paint()
        ..color = const Color(0xFF3A4136)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 16, 208, 262),
        const Radius.circular(14),
      ),
      Paint()
        ..color = spec.accent.withValues(alpha: 0.78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // Tela LCD interna com tonalidade retrô
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(24, 68, 192, 122),
        const Radius.circular(8),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF21291D), Color(0xFF181F15)],
        ).createShader(const Rect.fromLTWH(24, 68, 192, 122)),
    );
    canvas.drawLine(
      const Offset(24, 198),
      const Offset(216, 198),
      Paint()
        ..color = const Color(0xFF2F382B)
        ..strokeWidth = 1.2,
    );
    _drawText(canvas, 'OPEN-ULTRA', const Offset(120, 32),
        fontSize: 9.5, color: spec.accent, monospace: true, center: true);

    if (drawLiveOverlay) {
      _drawText(canvas, '$_ddmm   $_batText', const Offset(120, 52),
          fontSize: 10.5, color: spec.secondary, monospace: true, center: true);
      _drawText(canvas, '$_hh:$_mm', const Offset(102, 128),
          fontSize: 48,
          color: spec.accent,
          weight: FontWeight.w800,
          monospace: true,
          center: true);
      if (spec.showSeconds) {
        _drawText(canvas, _ss, const Offset(194, 138),
            fontSize: 18, color: spec.secondary, monospace: true, center: true);
      }
      _drawText(canvas, 'STP $_stepsText   HR $_hrText', const Offset(120, 226),
          fontSize: 12, color: spec.secondary, monospace: true, center: true);
      _drawText(canvas, 'KCAL $_calText', const Offset(120, 250),
          fontSize: 10.5, color: Colors.white54, monospace: true, center: true);
    }
  }

  // 14. PHOTO FACE (Foto da Galeria do usuário)
  void _paintPhotoFace(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF0A0D12),
    );
    if (photoImage != null) {
      paintImage(
        canvas: canvas,
        rect: const Rect.fromLTWH(0, 0, 240, 294),
        image: photoImage!,
        fit: BoxFit.cover,
      );
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 240, 294),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.45),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.58),
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(const Rect.fromLTWH(0, 0, 240, 294)),
      );
    }
    if (drawLiveOverlay) {
      const sh = [Shadow(blurRadius: 10, color: Colors.black87)];
      if (spec.analog) {
        _drawAnalogHands(canvas, const Offset(120, 147), 92,
            mainColor: spec.secondary, secColor: spec.accent);
      } else {
        _drawText(canvas, '$_hh:$_mm', const Offset(120, 74),
            fontSize: 58,
            color: spec.accent,
            weight: FontWeight.w800,
            shadows: sh,
            center: true);
        if (spec.showDate) {
          _drawText(canvas, '$_weekdayShort $_ddmm', const Offset(120, 118),
              fontSize: 13.5, color: Colors.white, shadows: sh, center: true);
        }
      }
      if (spec.showBattery) {
        _drawText(canvas, _batText, const Offset(194, 22),
            fontSize: 11.5, color: Colors.white, shadows: sh, center: true);
      }
      if (spec.showSteps) {
        _drawText(canvas, _stepsText, const Offset(48, 260),
            fontSize: 12.5, color: Colors.white, shadows: sh, center: true);
      }
      if (spec.showHeartRate) {
        _drawText(canvas, '♥ $_hrText', const Offset(192, 260),
            fontSize: 12.5, color: Colors.white, shadows: sh, center: true);
      }
    }
  }

  @override
  bool shouldRepaint(covariant WatchFacePainter oldDelegate) =>
      oldDelegate.spec != spec ||
      oldDelegate.now.second != now.second ||
      oldDelegate.photoImage != photoImage ||
      oldDelegate.liveSteps != liveSteps ||
      oldDelegate.liveHr != liveHr ||
      oldDelegate.liveCal != liveCal ||
      oldDelegate.liveBattery != liveBattery;
}

/// Moldura realista do relógio Ultra5 em titânio com botão Action laranja
/// à esquerda e coroa digital + botão lateral à direita.
class UltraWatchBezel extends StatelessWidget {
  final double width;
  final double height;
  final WatchFaceSpec spec;
  final DateTime now;
  final ui.Image? photoImage;
  final int? liveSteps;
  final int? liveHr;
  final int? liveCal;
  final int? liveBattery;
  final int stepGoal;

  const UltraWatchBezel({
    super.key,
    required this.width,
    required this.height,
    required this.spec,
    required this.now,
    this.photoImage,
    this.liveSteps,
    this.liveHr,
    this.liveCal,
    this.liveBattery,
    this.stepGoal = 8000,
  });

  @override
  Widget build(BuildContext context) {
    final s = width / 160.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Botão Action laranja na lateral esquerda
        Container(
          width: 3.4 * s,
          height: 22 * s,
          margin: EdgeInsets.only(bottom: 18 * s),
          decoration: BoxDecoration(
            color: const Color(0xFFFF6B00),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(3 * s),
              bottomLeft: Radius.circular(3 * s),
            ),
          ),
        ),
        // Caixa titânio escovado com reflexo sutil
        Container(
          width: width + 14 * s,
          height: height + 14 * s,
          padding: EdgeInsets.all(7 * s),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF475162),
                Color(0xFF1D222C),
                Color(0xFF313948),
              ],
            ),
            borderRadius: BorderRadius.circular(32 * s),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 1.0 * s,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 18 * s,
                offset: Offset(0, 10 * s),
              ),
            ],
          ),
          child: Container(
            padding: EdgeInsets.all(2.2 * s),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(25 * s),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(23 * s),
              child: CustomPaint(
                size: Size(width, height),
                painter: WatchFacePainter(
                  spec: spec,
                  now: now,
                  photoImage: photoImage,
                  liveSteps: liveSteps,
                  liveHr: liveHr,
                  liveCal: liveCal,
                  liveBattery: liveBattery,
                  stepGoal: stepGoal,
                ),
              ),
            ),
          ),
        ),
        // Coroa digital + botão lateral direito
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5.5 * s,
              height: 26 * s,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6B778D), Color(0xFF333D4E)],
                ),
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(3 * s),
                  bottomRight: Radius.circular(3 * s),
                ),
              ),
            ),
            SizedBox(height: 10 * s),
            Container(
              width: 3.5 * s,
              height: 28 * s,
              decoration: BoxDecoration(
                color: const Color(0xFF3E4654),
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(2 * s),
                  bottomRight: Radius.circular(2 * s),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Exportador WYSIWYG Skia -> BCSDIAL (.bin pronto para gravar no Ultra5)
// -----------------------------------------------------------------------------

/// Downsample exato por média de área (`scale x scale`) a partir de RGBA
/// pré-multiplicado do Skia, devolvendo **straight RGBA** limpo (sem halo escuro
/// nas bordas semi-transparentes, pronto para `op=2` hardware do Ultra5).
Uint8List _downsamplePremulToStraightRgba({
  required Uint8List src,
  required int targetWidth,
  required int targetHeight,
  required int scale,
  bool forceOpaque = false,
}) {
  final srcW = targetWidth * scale;
  final out = Uint8List(targetWidth * targetHeight * 4);
  final area = scale * scale;
  final halfArea = area >> 1;

  for (var y = 0; y < targetHeight; y++) {
    final sy0 = y * scale;
    for (var x = 0; x < targetWidth; x++) {
      final sx0 = x * scale;
      var sumR = 0;
      var sumG = 0;
      var sumB = 0;
      var sumA = 0;
      for (var dy = 0; dy < scale; dy++) {
        var rowIdx = ((sy0 + dy) * srcW + sx0) * 4;
        for (var dx = 0; dx < scale; dx++) {
          sumR += src[rowIdx];
          sumG += src[rowIdx + 1];
          sumB += src[rowIdx + 2];
          sumA += src[rowIdx + 3];
          rowIdx += 4;
        }
      }
      final dst = (y * targetWidth + x) * 4;
      if (forceOpaque) {
        out[dst] = (sumR + halfArea) ~/ area;
        out[dst + 1] = (sumG + halfArea) ~/ area;
        out[dst + 2] = (sumB + halfArea) ~/ area;
        out[dst + 3] = 255;
      } else {
        final avgA = (sumA + halfArea) ~/ area;
        if (avgA == 0 || sumA == 0) {
          out[dst] = 0;
          out[dst + 1] = 0;
          out[dst + 2] = 0;
          out[dst + 3] = 0;
        } else {
          out[dst] = ((sumR * 255 + (sumA >> 1)) ~/ sumA).clamp(0, 255);
          out[dst + 1] = ((sumG * 255 + (sumA >> 1)) ~/ sumA).clamp(0, 255);
          out[dst + 2] = ((sumB * 255 + (sumA >> 1)) ~/ sumA).clamp(0, 255);
          out[dst + 3] = avgA;
        }
      }
    }
  }
  return out;
}

Future<Uint8List> _renderPainterRgba({
  required CustomPainter painter,
  required int width,
  required int height,
  int supersample = 3,
}) async {
  final hiW = width * supersample;
  final hiH = height * supersample;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, hiW.toDouble(), hiH.toDouble()),
  );
  painter.paint(canvas, Size(hiW.toDouble(), hiH.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(hiW, hiH);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  if (bytes == null) {
    throw StateError('Falha ao rasterizar canvas ${width}x$height.');
  }
  if (supersample <= 1) {
    return bytes.buffer.asUint8List();
  }
  return _downsamplePremulToStraightRgba(
    src: bytes.buffer.asUint8List(),
    targetWidth: width,
    targetHeight: height,
    scale: supersample,
    forceOpaque: true,
  );
}

Future<CustomDigitSpriteSet> _renderSkiaDigitSprites({
  required List<String> chars,
  required int cellWidth,
  required int cellHeight,
  required double fontSize,
  required Color color,
  required FontWeight weight,
  FontStyle fontStyle = FontStyle.normal,
  bool monospace = false,
  bool outline = false,
  int matteArgb = 0xFF05070A,
}) async {
  const supersample = 3;
  final hiW = cellWidth * supersample;
  final hiH = cellHeight * supersample;
  final glyphs = <Uint8List>[];
  for (final ch in chars) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, hiW.toDouble(), hiH.toDouble()),
    );
    canvas.scale(supersample.toDouble(), supersample.toDouble());
    if (outline) {
      final strokeTp = TextPainter(
        text: TextSpan(
          text: ch,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: weight,
            fontStyle: fontStyle,
            fontFamily: monospace ? 'monospace' : null,
            height: 1.0,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.0
              ..color = Colors.black,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      strokeTp.paint(
        canvas,
        Offset(
          (cellWidth - strokeTp.width) / 2,
          (cellHeight - strokeTp.height) / 2,
        ),
      );
    }

    final tp = TextPainter(
      text: TextSpan(
        text: ch,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: weight,
          fontStyle: fontStyle,
          fontFamily: monospace ? 'monospace' : null,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset((cellWidth - tp.width) / 2, (cellHeight - tp.height) / 2),
    );

    final pic = recorder.endRecording();
    final uiImg = await pic.toImage(hiW, hiH);
    final bd = await uiImg.toByteData(format: ui.ImageByteFormat.rawRgba);
    uiImg.dispose();
    if (bd == null) {
      throw StateError('Falha ao renderizar glifo "$ch".');
    }
    final straightRgba = _downsamplePremulToStraightRgba(
      src: bd.buffer.asUint8List(),
      targetWidth: cellWidth,
      targetHeight: cellHeight,
      scale: supersample,
      forceOpaque: false,
    );
    glyphs.add(
      BcsDialFile.encodeFmt1FromRgba(
        width: cellWidth,
        height: cellHeight,
        rgbaBytes: straightRgba,
        matteArgb: matteArgb,
        useHardwareAlpha: true,
      ),
    );
  }
  return CustomDigitSpriteSet(
    width: cellWidth,
    height: cellHeight,
    glyphsFmt1: glyphs,
  );
}

/// Renderiza 10 frames HD (`108×108`, `fmt=1` com anti-aliasing hardware `op=0x02`)
/// para animação nativa `t=0x04` dos 3 anéis da watchface Atividade no Ultra5.
/// Ao acender a tela, os 3 anéis sobem suavemente (ease-out) e pulsam em neon.
Future<CustomAnimationSpriteSet> _renderActivityRingsAnimation() async {
  const size = 108;
  const supersample = 2;
  const hiSize = size * supersample;
  const center = Offset(size / 2.0, size / 2.0);
  const frameCount = 10;

  // Fases de subida fluida (ease-out) nos frames 0..5 + pulso luminoso nos frames 6..9
  const moveTargets = [0.16, 0.34, 0.54, 0.72, 0.84, 0.90, 0.92, 0.90, 0.88, 0.90];
  const stepsTargets = [0.12, 0.26, 0.44, 0.62, 0.74, 0.80, 0.82, 0.80, 0.78, 0.80];
  const hrTargets = [0.10, 0.22, 0.36, 0.50, 0.62, 0.68, 0.70, 0.68, 0.66, 0.68];
  const pulses = [0.85, 0.90, 0.95, 1.00, 1.00, 1.00, 1.12, 0.96, 0.88, 0.98];

  final frames = <Uint8List>[];
  for (var f = 0; f < frameCount; f++) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, hiSize.toDouble(), hiSize.toDouble()),
    );
    canvas.scale(supersample.toDouble(), supersample.toDouble());

    final pulse = pulses[f];
    final rings = <(double r, Color start, Color end, double frac)>[
      (46, const Color(0xFFFF2D55), const Color(0xFFFF5E3A), moveTargets[f]),
      (34, const Color(0xFFA3E635), const Color(0xFF4ADE80), stepsTargets[f]),
      (22, const Color(0xFF06B6D4), const Color(0xFF38BDF8), hrTargets[f]),
    ];

    for (final ring in rings) {
      final rect = Rect.fromCircle(center: center, radius: ring.$1);
      final sweep = 2 * math.pi * ring.$4;

      // Halo neon suave sob o arco
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..color = ring.$2.withValues(alpha: (0.28 * pulse).clamp(0.0, 0.42))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11.2
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
      );
      // Arco principal com gradiente angular vibrante
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..shader = SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: 1.5 * math.pi,
            colors: [ring.$2, ring.$3, ring.$2],
            transform: const GradientRotation(-math.pi / 2),
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9.0
          ..strokeCap = StrokeCap.round,
      );

      // Ponto luminoso especular na ponta do arco
      final endAngle = -math.pi / 2 + sweep;
      final tip = Offset(
        center.dx + math.cos(endAngle) * ring.$1,
        center.dy + math.sin(endAngle) * ring.$1,
      );
      canvas.drawCircle(
        tip,
        3.0,
        Paint()..color = Colors.white.withValues(alpha: (0.85 * pulse).clamp(0.0, 1.0)),
      );
    }

    final pic = recorder.endRecording();
    final uiImg = await pic.toImage(hiSize, hiSize);
    final bd = await uiImg.toByteData(format: ui.ImageByteFormat.rawRgba);
    uiImg.dispose();
    if (bd == null) {
      throw StateError('Falha ao renderizar frame $f da animação dos anéis.');
    }
    final straightRgba = _downsamplePremulToStraightRgba(
      src: bd.buffer.asUint8List(),
      targetWidth: size,
      targetHeight: size,
      scale: supersample,
      forceOpaque: false,
    );
    frames.add(
      BcsDialFile.encodeFmt1FromRgba(
        width: size,
        height: size,
        rgbaBytes: straightRgba,
        useHardwareAlpha: true,
        dither: true,
      ),
    );
  }

  return CustomAnimationSpriteSet(
    x: 10, // center = (10 + 54, 68 + 54) = (64, 122) — exato sobre os trilhos
    y: 68,
    width: size,
    height: size,
    speed: 0x06,
    framesFmt1: frames,
  );
}

/// Renderiza 8 frames HD (`108×38`, `fmt=1` anti-aliased) para animação nativa `t=0x04`
/// das barras de telemetria cardíaca no card central da watchface Ultra Pro.
Future<CustomAnimationSpriteSet> _renderUltraProWaveAnimation(Color accent) async {
  const width = 108;
  const height = 38;
  const supersample = 2;
  const hiW = width * supersample;
  const hiH = height * supersample;
  const frameCount = 8;
  const baseHeights = [10, 18, 28, 14, 24, 32, 16, 22, 12, 26, 20, 14];

  final frames = <Uint8List>[];
  for (var f = 0; f < frameCount; f++) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, hiW.toDouble(), hiH.toDouble()),
    );
    canvas.scale(supersample.toDouble(), supersample.toDouble());

    for (var i = 0; i < baseHeights.length; i++) {
      final h = baseHeights[(i + f) % baseHeights.length].toDouble();
      final bx = 3.0 + i * 8.6;
      final isPeak = h >= 26;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(bx, height - 2 - h, 4.6, h),
          const Radius.circular(2.3),
        ),
        Paint()..color = isPeak ? accent : const Color(0xFFFF375F),
      );
    }

    final pic = recorder.endRecording();
    final uiImg = await pic.toImage(hiW, hiH);
    final bd = await uiImg.toByteData(format: ui.ImageByteFormat.rawRgba);
    uiImg.dispose();
    if (bd == null) {
      throw StateError('Falha ao renderizar frame $f da animação Ultra Pro.');
    }
    final straightRgba = _downsamplePremulToStraightRgba(
      src: bd.buffer.asUint8List(),
      targetWidth: width,
      targetHeight: height,
      scale: supersample,
      forceOpaque: false,
    );
    frames.add(
      BcsDialFile.encodeFmt1FromRgba(
        width: width,
        height: height,
        rgbaBytes: straightRgba,
        useHardwareAlpha: true,
        dither: true,
      ),
    );
  }

  return CustomAnimationSpriteSet(
    x: 101,
    y: 158,
    width: width,
    height: height,
    speed: 0x05,
    framesFmt1: frames,
  );
}

/// Renderiza 5 níveis reais de bateria (`t=0x03 f=0x06`, 0%..100%) em meia-lua aberta
/// à esquerda do card central da watchface Ultra 3 (`58×46`, `fmt=1` anti-aliased).
Future<CustomBatteryGaugeSet> _renderUltra3BatteryHorseshoe(Color accent) async {
  const width = 58;
  const height = 46;
  const supersample = 2;
  const hiW = width * supersample;
  const hiH = height * supersample;
  const center = Offset(29, 27);
  const fracs = [0.06, 0.25, 0.50, 0.75, 1.00];

  final sprites = <Uint8List>[];
  for (var lv = 0; lv < 5; lv++) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, hiW.toDouble(), hiH.toDouble()),
    );
    canvas.scale(supersample.toDouble(), supersample.toDouble());

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 22),
      math.pi * 0.92,
      math.pi * 1.16,
      false,
      Paint()
        ..color = const Color(0xFF333742)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round,
    );
    final sweep = math.pi * 1.16 * fracs[lv];
    final activeColor = lv == 0 ? const Color(0xFFFF375F) : accent;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 22),
      math.pi * 0.92,
      sweep,
      false,
      Paint()
        ..color = activeColor.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round,
    );
    final endA = math.pi * 0.92 + sweep;
    canvas.drawCircle(
      Offset(center.dx + math.cos(endA) * 22, center.dy + math.sin(endA) * 22),
      3.6,
      Paint()..color = activeColor,
    );

    final pic = recorder.endRecording();
    final uiImg = await pic.toImage(hiW, hiH);
    final bd = await uiImg.toByteData(format: ui.ImageByteFormat.rawRgba);
    uiImg.dispose();
    if (bd == null) {
      throw StateError('Falha ao renderizar nível $lv do arco de bateria.');
    }
    final straightRgba = _downsamplePremulToStraightRgba(
      src: bd.buffer.asUint8List(),
      targetWidth: width,
      targetHeight: height,
      scale: supersample,
      forceOpaque: false,
    );
    sprites.add(
      BcsDialFile.encodeFmt1FromRgba(
        width: width,
        height: height,
        rgbaBytes: straightRgba,
        useHardwareAlpha: true,
        dither: true,
      ),
    );
  }

  return CustomBatteryGaugeSet(
    x: 30, // center = (30+29, 141+27) = (59, 168)
    y: 141,
    width: width,
    height: height,
    levelSpritesFmt1: sprites,
  );
}

/// Renderiza 5 níveis reais de bateria (`t=0x03 f=0x06`, 0%..100%) no anel circular
/// verde superior esquerdo da watchface Ultra Pro (`44×44`, `fmt=1` anti-aliased).
Future<CustomBatteryGaugeSet> _renderUltraProBatteryRing() async {
  const size = 44;
  const supersample = 2;
  const hiSize = size * supersample;
  const center = Offset(22, 22);
  const fracs = [0.08, 0.25, 0.50, 0.75, 1.00];

  final sprites = <Uint8List>[];
  for (var lv = 0; lv < 5; lv++) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, hiSize.toDouble(), hiSize.toDouble()),
    );
    canvas.scale(supersample.toDouble(), supersample.toDouble());

    canvas.drawCircle(
      center,
      18,
      Paint()
        ..color = const Color(0xFF102A18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6,
    );
    final ringColor = lv == 0 ? const Color(0xFFFF375F) : const Color(0xFF30D158);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 18),
      -math.pi / 2,
      2 * math.pi * fracs[lv],
      false,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round,
    );

    final pic = recorder.endRecording();
    final uiImg = await pic.toImage(hiSize, hiSize);
    final bd = await uiImg.toByteData(format: ui.ImageByteFormat.rawRgba);
    uiImg.dispose();
    if (bd == null) {
      throw StateError('Falha ao renderizar anel de bateria nível $lv.');
    }
    final straightRgba = _downsamplePremulToStraightRgba(
      src: bd.buffer.asUint8List(),
      targetWidth: size,
      targetHeight: size,
      scale: supersample,
      forceOpaque: false,
    );
    sprites.add(
      BcsDialFile.encodeFmt1FromRgba(
        width: size,
        height: size,
        rgbaBytes: straightRgba,
        useHardwareAlpha: true,
        dither: true,
      ),
    );
  }

  return CustomBatteryGaugeSet(
    x: 26, // center = (26+22, 14+22) = (48, 36)
    y: 14,
    width: size,
    height: size,
    levelSpritesFmt1: sprites,
  );
}

Future<CustomHandSprite> _renderSkiaHandFmt8({
  required int width,
  required int height,
  required Color color,
  required double bodyWidth,
  bool hollow = false,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );
  final cx = width / 2.0;
  canvas.drawLine(
    Offset(cx, height - 2.0),
    Offset(cx, bodyWidth / 2 + 1.0),
    Paint()
      ..color = color
      ..strokeWidth = bodyWidth
      ..strokeCap = StrokeCap.round,
  );
  if (hollow && bodyWidth >= 4.0) {
    canvas.drawLine(
      Offset(cx, height * 0.78),
      Offset(cx, height * 0.16),
      Paint()
        ..color = const Color(0xFF07090D)
        ..strokeWidth = (bodyWidth * 0.36).clamp(1.6, 3.0)
        ..strokeCap = StrokeCap.round,
    );
  }
  final pic = recorder.endRecording();
  final uiImg = await pic.toImage(width, height);
  final bd = await uiImg.toByteData(format: ui.ImageByteFormat.rawRgba);
  uiImg.dispose();
  if (bd == null) {
    throw StateError('Falha ao renderizar ponteiro fmt=8.');
  }
  return CustomHandSprite(
    width: width,
    height: height,
    fmt8Bytes: BcsDialFile.encodeFmt8FromRgba(
      width: width,
      height: height,
      rgbaBytes: bd.buffer.asUint8List(),
    ),
  );
}

DialWidgetLayoutSpec _layoutForStyle(WatchFaceSpec spec) {
  switch (spec.style) {
    case DialPresetStyle.ultra3:
      return const DialWidgetLayoutSpec(
        hourX: 36,
        hourY: 62,
        minX: 128,
        minY: 62,
        weekdayX: 66,
        weekdayY: 37,
        dateX: 116,
        dateY: 37,
        batteryX: 40,
        batteryY: 157,
        batteryW: 38,
        batteryAlign: 1, // 1=centro no firmware Ultra5 (centro x=59)
        stepsX: 105,
        stepsY: 163,
        stepsW: 100,
        stepsAlign: 1, // 1=centro no firmware Ultra5 (centro x=155, sob "Passos")
        hrX: 36,
        hrY: 226,
        hrW: 40,
        hrAlign: 1, // 1=centro no firmware Ultra5 (círculo esquerdo x=56)
        tempX: 100,
        tempY: 226,
        tempW: 40,
        tempAlign: 1, // 1=centro no firmware Ultra5 (círculo central x=120)
        calX: 164,
        calY: 226,
        calW: 40,
        calAlign: 1, // 1=centro no firmware Ultra5 (círculo direito x=184)
      );
    case DialPresetStyle.ultraPro:
      return const DialWidgetLayoutSpec(
        hourX: 28,
        hourY: 66,
        minX: 116,
        minY: 66,
        secX: 192,
        secY: 100,
        weekdayX: 98,
        weekdayY: 15,
        dateX: 95,
        dateY: 35,
        batteryX: 29,
        batteryY: 29,
        batteryW: 24,
        batteryAlign: 2,
        hrX: 34,
        hrY: 162,
        hrW: 56,
        hrAlign: 0,
        stepsX: 31,
        stepsY: 241,
        stepsW: 44,
        stepsAlign: 0,
        calX: 105,
        calY: 241,
        calW: 36,
        calAlign: 0,
      );
    case DialPresetStyle.modularUltra:
      return const DialWidgetLayoutSpec(
        hourX: 76,
        hourY: 60,
        minX: 76,
        minY: 129,
        secX: 168,
        secY: 162,
        weekdayX: 25,
        weekdayY: 25,
        dateX: 82,
        dateY: 29,
        // align=2 no firmware Ultra5 alinha à direita (165+34=199), colado no '%' em 204.5
        batteryX: 165,
        batteryY: 26,
        batteryW: 34,
        batteryAlign: 2,
        // Alinhamento 0 (esquerda) evita o deslocamento à direita do firmware Ultra5 (align=2)
        stepsX: 26,
        stepsY: 242,
        stepsW: 52,
        stepsAlign: 0,
        hrX: 108,
        hrY: 242,
        hrW: 40,
        hrAlign: 0,
        calX: 175,
        calY: 241,
        calW: 44,
        calAlign: 0,
      );
    case DialPresetStyle.fluxWatch:
    case DialPresetStyle.numeralsDuo:
      return const DialWidgetLayoutSpec(
        hourX: 60,
        hourY: 46,
        minX: 60,
        minY: 154,
        dateX: 22,
        dateY: 14,
        batteryX: 178,
        batteryY: 14,
      );
    case DialPresetStyle.solarDial:
      return const DialWidgetLayoutSpec(
        hourX: 46,
        hourY: 196,
        minX: 128,
        minY: 196,
        dateX: 20,
        dateY: 16,
        batteryX: 178,
        batteryY: 16,
      );
    case DialPresetStyle.nikeDigital:
      return const DialWidgetLayoutSpec(
        hourX: 72,
        hourY: 62,
        minX: 78,
        minY: 132,
        secX: 188,
        secY: 168,
        dateX: 20,
        dateY: 18,
        batteryX: 178,
        batteryY: 18,
        stepsX: 40,
        stepsY: 246,
        hrX: 152,
        hrY: 246,
      );
    case DialPresetStyle.activityDigital:
      return const DialWidgetLayoutSpec(
        hourX: 126,
        hourY: 62,
        minX: 126,
        minY: 122,
        secX: 204,
        secY: 152,
        dateX: 20,
        dateY: 18,
        batteryX: 174,
        batteryY: 18,
        batteryW: 34,
        batteryAlign: 2,
        stepsX: 26,
        stepsY: 214,
        stepsW: 52,
        stepsAlign: 0,
        calX: 103,
        calY: 214,
        calW: 44,
        calAlign: 0,
        hrX: 178,
        hrY: 214,
        hrW: 40,
        hrAlign: 0,
      );
    case DialPresetStyle.garminTactical:
    case DialPresetStyle.gshockRetro:
      return const DialWidgetLayoutSpec(
        hourX: 30,
        hourY: 102,
        minX: 112,
        minY: 102,
        secX: 188,
        secY: 128,
        dateX: 22,
        dateY: 34,
        batteryX: 168,
        batteryY: 34,
        stepsX: 34,
        stepsY: 236,
        hrX: 148,
        hrY: 236,
        calX: 148,
        calY: 256,
      );
    case DialPresetStyle.wayfinder:
      return const DialWidgetLayoutSpec(
        hourX: 0,
        hourY: 0,
        minX: 0,
        minY: 0,
        dateX: 12,
        dateY: 20,
        batteryX: 186,
        batteryY: 20,
        stepsX: 12,
        stepsY: 258,
        hrX: 188,
        hrY: 258,
      );
    default:
      return const DialWidgetLayoutSpec(
        hourX: 44,
        hourY: 50,
        minX: 128,
        minY: 50,
        dateX: 92,
        dateY: 88,
        batteryX: 176,
        batteryY: 18,
        stepsX: 22,
        stepsY: 250,
        hrX: 170,
        hrY: 250,
      );
  }
}

List<DialTouchHotspot> _touchHotspotsForStyle(WatchFaceSpec spec) {
  switch (spec.style) {
    case DialPresetStyle.ultra3:
      return const [
        DialTouchHotspot(
            x: 24, y: 132, width: 68, height: 64, action: DialTouchHotspot.actionBattery),
        DialTouchHotspot(
            x: 92, y: 132, width: 124, height: 64, action: DialTouchHotspot.actionActivity),
        DialTouchHotspot(
            x: 28, y: 208, width: 56, height: 56, action: DialTouchHotspot.actionHeartRate),
        DialTouchHotspot(
            x: 92, y: 208, width: 56, height: 56, action: DialTouchHotspot.actionWeather),
        DialTouchHotspot(
            x: 156, y: 208, width: 56, height: 56, action: DialTouchHotspot.actionActivity),
      ];
    case DialPresetStyle.ultraPro:
      return const [
        DialTouchHotspot(
            x: 24, y: 14, width: 48, height: 44, action: DialTouchHotspot.actionBattery),
        DialTouchHotspot(
            x: 24, y: 136, width: 192, height: 68, action: DialTouchHotspot.actionHeartRate),
        DialTouchHotspot(
            x: 24, y: 217, width: 56, height: 56, action: DialTouchHotspot.actionActivity),
        DialTouchHotspot(
            x: 92, y: 217, width: 56, height: 56, action: DialTouchHotspot.actionActivity),
        DialTouchHotspot(
            x: 160, y: 217, width: 56, height: 56, action: DialTouchHotspot.actionActivity),
      ];
    case DialPresetStyle.modularUltra:
      return const [
        DialTouchHotspot(
            x: 150, y: 16, width: 72, height: 34, action: DialTouchHotspot.actionBattery),
        DialTouchHotspot(
            x: 16, y: 214, width: 65, height: 62, action: DialTouchHotspot.actionActivity),
        DialTouchHotspot(
            x: 87, y: 214, width: 65, height: 62, action: DialTouchHotspot.actionHeartRate),
        DialTouchHotspot(
            x: 158, y: 214, width: 65, height: 62, action: DialTouchHotspot.actionActivity),
      ];
    case DialPresetStyle.activityDigital:
      return const [
        DialTouchHotspot(
            x: 160, y: 10, width: 68, height: 36, action: DialTouchHotspot.actionBattery),
        DialTouchHotspot(
            x: 10, y: 68, width: 108, height: 108, action: DialTouchHotspot.actionActivity),
        DialTouchHotspot(
            x: 16, y: 204, width: 140, height: 74, action: DialTouchHotspot.actionActivity),
        DialTouchHotspot(
            x: 158, y: 204, width: 68, height: 74, action: DialTouchHotspot.actionHeartRate),
      ];
    default:
      return const [];
  }
}

/// Exporta uma `WatchFaceSpec` completa para `.bin` BCSDIAL usando o motor Skia:
/// - Fundo `240x294` JPEG idêntico ao preview (sem hora gravada por cima)
/// - Miniatura `160x189` `fmt=1` arredondada com o mostrador completo
/// - Tipografia anti-aliased `fmt=1` ou ponteiros esculpidos `fmt=8`
Future<Uint8List> exportWatchFaceToBcsDialBin({
  required WatchFaceSpec spec,
  ui.Image? photoImage,
  int previewWidth = 160,
  int previewHeight = 189,
  String? versionStamp,
}) async {
  final now = DateTime.now();
  final stamp = versionStamp ??
      '${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}'
          '${now.hour.toString().padLeft(2, '0')}'
          '${now.minute.toString().padLeft(2, '0')}'
          '${now.second.toString().padLeft(2, '0')}';

  // 1. Fundo 240x294 em supersampling 3x (720x882 -> 240x294):
  // - Smartfaces gráficas/vetoriais: RGB565 SEM PERDA (`fmt=1` RLE ou `fmt=0` bruto)
  //   com dithering ordenado Bayer 4x4 (mesmo padrão de 10/13 dials oficiais do Ultra5 —
  //   zero borrado YUV 4:2:0 e zero ruído JPEG em bordas finas e rótulos!).
  // - Mostrador de Foto da galeria: JPEG `fmt=3` YUV 4:2:0 (qualidade alta para fotos).
  final isPhotoStyle = spec.style == DialPresetStyle.photo;
  final bgRgba = await _renderPainterRgba(
    painter: WatchFacePainter(
      spec: spec,
      now: now,
      photoImage: photoImage,
      drawLiveOverlay: false,
    ),
    width: 240,
    height: 294,
    supersample: 3,
  );

  Uint8List? bgFmt1;
  Uint8List? bgFmt0;
  Uint8List? bgJpeg;
  if (isPhotoStyle) {
    final bgImg = img.Image.fromBytes(
      width: 240,
      height: 294,
      bytes: bgRgba.buffer,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    var quality = 90;
    bgJpeg = Uint8List.fromList(
      img.encodeJpg(bgImg, quality: quality, chroma: img.JpegChroma.yuv420),
    );
    while (bgJpeg!.length > 58000 && quality > 42) {
      quality -= 8;
      bgJpeg = Uint8List.fromList(
        img.encodeJpg(bgImg, quality: quality, chroma: img.JpegChroma.yuv420),
      );
    }
  } else {
    const rawRgb565Size = 240 * 294 * 2;
    final candidateFmt1 = BcsDialFile.encodeFmt1FromRgba(
      width: 240,
      height: 294,
      rgbaBytes: bgRgba,
      alphaThreshold: 0, // Fundo 100% opaco sem perda
      dither: true,
    );
    if (candidateFmt1.length < rawRgb565Size) {
      bgFmt1 = candidateFmt1;
    } else {
      bgFmt0 = BcsDialFile.encodeFmt0FromRgba(
        width: 240,
        height: 294,
        rgbaBytes: bgRgba,
        dither: true,
      );
    }
  }

  // 2. Miniatura arredondada 160x189 (fmt=1 com supersampling 2x e cantos anti-aliased op=2)
  final prevRgba = await _renderPainterRgba(
    painter: WatchFacePainter(
      spec: spec,
      now: now,
      photoImage: photoImage,
      drawLiveOverlay: true,
    ),
    width: previewWidth,
    height: previewHeight,
    supersample: 2,
  );
  final radius = previewWidth * 0.20;
  for (var y = 0; y < previewHeight; y++) {
    for (var x = 0; x < previewWidth; x++) {
      final dx = x < radius
          ? radius - x - 0.5
          : (x >= previewWidth - radius ? x - (previewWidth - radius) + 0.5 : 0.0);
      final dy = y < radius
          ? radius - y - 0.5
          : (y >= previewHeight - radius ? y - (previewHeight - radius) + 0.5 : 0.0);
      if (dx > 0 && dy > 0) {
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist >= radius + 0.5) {
          prevRgba[(y * previewWidth + x) * 4 + 3] = 0;
        } else if (dist > radius - 0.5) {
          final cov = (radius + 0.5 - dist).clamp(0.0, 1.0);
          prevRgba[(y * previewWidth + x) * 4 + 3] = (cov * 255).round();
        }
      }
    }
  }
  final previewFmt1 = BcsDialFile.encodeFmt1FromRgba(
    width: previewWidth,
    height: previewHeight,
    rgbaBytes: prevRgba,
    useHardwareAlpha: true,
    dither: true,
  );

  // 3. Sprites de tipografia (digital) OU ponteiros esculpidos (analógico)
  CustomDigitSpriteSet? hourDigits;
  CustomDigitSpriteSet? minDigits;
  CustomDigitSpriteSet? secondDigits;
  CustomHandSprite? hourHand;
  CustomHandSprite? minHand;
  CustomHandSprite? secHand;

  final isUltra3 = spec.style == DialPresetStyle.ultra3;
  final isUltraPro = spec.style == DialPresetStyle.ultraPro;
  final isModularUltra = spec.style == DialPresetStyle.modularUltra;
  final isActivityDigital = spec.style == DialPresetStyle.activityDigital;
  final isHdModular = isModularUltra || isActivityDigital;
  final isMono = spec.style == DialPresetStyle.garminTactical ||
      spec.style == DialPresetStyle.gshockRetro;
  final isItalic = spec.style == DialPresetStyle.nikeDigital;
  final isPhoto = spec.style == DialPresetStyle.photo;
  final isGiant = spec.style == DialPresetStyle.fluxWatch ||
      spec.style == DialPresetStyle.numeralsDuo;
  final isCompact = spec.style == DialPresetStyle.solarDial || isMono;

  if (spec.analog) {
    final hollow = spec.style == DialPresetStyle.wayfinder ||
        spec.style == DialPresetStyle.chronographPro;
    hourHand = await _renderSkiaHandFmt8(
      width: 14,
      height: 56,
      color: spec.secondary,
      bodyWidth: hollow ? 7.6 : 5.4,
      hollow: hollow,
    );
    minHand = await _renderSkiaHandFmt8(
      width: 12,
      height: 82,
      color: spec.secondary,
      bodyWidth: hollow ? 5.6 : 3.8,
      hollow: hollow,
    );
    secHand = await _renderSkiaHandFmt8(
      width: 8,
      height: 94,
      color: spec.accent,
      bodyWidth: 2.2,
    );
  } else {
    final cellW = isGiant
        ? 52
        : (isModularUltra
            ? 44
            : ((isActivityDigital || isUltra3)
                ? 38
                : (isUltraPro ? 36 : (isCompact ? 34 : 36))));
    final cellH = isGiant
        ? 96
        : (isModularUltra
            ? 68
            : (isUltraPro
                ? 60
                : (isUltra3
                    ? 58
                    : (isActivityDigital ? 56 : (isCompact ? 50 : 62)))));
    final fSize = isGiant
        ? 88.0
        : (isModularUltra
            ? 78.0
            : ((isActivityDigital || isUltraPro || isUltra3)
                ? 64.0
                : (isCompact ? 46.0 : 60.0)));
    const digits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    hourDigits = await _renderSkiaDigitSprites(
      chars: digits,
      cellWidth: cellW,
      cellHeight: cellH,
      fontSize: fSize,
      color: (isUltraPro || isUltra3) ? spec.secondary : spec.accent,
      weight: isUltra3
          ? FontWeight.w700
          : ((isGiant || isHdModular || isUltraPro)
              ? FontWeight.w900
              : FontWeight.w800),
      fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
      monospace: isMono,
      outline: isPhoto,
    );
    if (!isUltraPro &&
        !isUltra3 &&
        (spec.secondary.toARGB32() != spec.accent.toARGB32() || isHdModular)) {
      minDigits = await _renderSkiaDigitSprites(
        chars: digits,
        cellWidth: cellW,
        cellHeight: cellH,
        fontSize: fSize,
        color: spec.secondary,
        weight: isGiant ? FontWeight.w900 : FontWeight.w800,
        fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
        monospace: isMono,
        outline: isPhoto,
      );
    }
    if (isModularUltra && spec.showSeconds) {
      secondDigits = await _renderSkiaDigitSprites(
        chars: digits,
        cellWidth: 19,
        cellHeight: 32,
        fontSize: 29.0,
        color: spec.accent,
        weight: FontWeight.w700,
        outline: false,
      );
    } else if (isActivityDigital && spec.showSeconds) {
      secondDigits = await _renderSkiaDigitSprites(
        chars: digits,
        cellWidth: 14,
        cellHeight: 24,
        fontSize: 22.0,
        color: spec.accent,
        weight: FontWeight.w800,
        outline: false,
      );
    } else if (isUltraPro && spec.showSeconds) {
      secondDigits = await _renderSkiaDigitSprites(
        chars: digits,
        cellWidth: 12,
        cellHeight: 22,
        fontSize: 20.0,
        color: spec.accent,
        weight: FontWeight.w800,
        outline: false,
      );
    }
  }

  // Fontes pequenas coloridas por função (idênticas ao preview no celular!)
  const smallChars = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '/'];
  const smallDigitsOnly = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];

  final smallCellW = (isHdModular || isUltra3) ? 11 : (isUltraPro ? 9 : 10);
  final smallCellH = (isHdModular || isUltra3) ? 20 : 16;
  final smallFontSize =
      (isHdModular || isUltra3) ? 18.0 : (isUltraPro ? 14.0 : 13.5);
  final metricWeight =
      (isHdModular || isUltraPro || isUltra3) ? FontWeight.w900 : FontWeight.w800;

  final accentSmallDigits = await _renderSkiaDigitSprites(
    chars: smallChars,
    cellWidth: smallCellW,
    cellHeight: smallCellH,
    fontSize: smallFontSize,
    color: spec.accent,
    weight: metricWeight,
    monospace: isMono,
    outline: isPhoto,
  );
  final dateSmallDigits =
      ((isHdModular || isUltraPro || isUltra3) && spec.showDate)
          ? await _renderSkiaDigitSprites(
              chars: smallChars,
              cellWidth: isUltra3 ? 9 : 10,
              cellHeight: 18,
              fontSize: isUltra3 ? 13.5 : (isUltraPro ? 15.5 : 15.0),
              color: spec.secondary,
              weight: isUltra3 ? FontWeight.w700 : FontWeight.w800,
              monospace: isMono,
              outline: isPhoto,
            )
          : null;
  final batterySmallDigits = spec.showBattery
      ? await _renderSkiaDigitSprites(
          chars: smallDigitsOnly,
          cellWidth: isUltra3 ? 9 : (isUltraPro ? 8 : (isHdModular ? 10 : smallCellW)),
          cellHeight: isUltra3 ? 17 : (isUltraPro ? 15 : (isHdModular ? 18 : smallCellH)),
          fontSize: isUltra3 ? 15.5 : (isUltraPro ? 13.5 : (isHdModular ? 16.0 : smallFontSize)),
          color: isUltra3
              ? spec.accent
              : (isUltraPro
                  ? const Color(0xFF30D158)
                  : const Color(0xFF22C55E)),
          weight: isUltraPro ? FontWeight.w900 : FontWeight.w800,
          monospace: isMono,
          outline: isPhoto,
        )
      : null;
  final hrSmallDigits = spec.showHeartRate
      ? await _renderSkiaDigitSprites(
          chars: smallDigitsOnly,
          cellWidth: isUltraPro ? 14 : (isUltra3 ? 11 : smallCellW),
          cellHeight: isUltraPro ? 24 : (isUltra3 ? 20 : smallCellH),
          fontSize: isUltraPro
              ? 22.0
              : ((isHdModular || isUltra3) ? 18.0 : 14.0),
          color: isUltra3
              ? Colors.white
              : (isUltraPro
                  ? const Color(0xFFFF375F)
                  : (isActivityDigital
                      ? const Color(0xFF22D3EE)
                      : (isModularUltra
                          ? const Color(0xFFFF383C)
                          : const Color(0xFFF43F5E)))),
          weight: isUltra3 ? FontWeight.w800 : metricWeight,
          monospace: isMono,
          outline: isPhoto,
        )
      : null;
  final calSmallDigits = spec.showCalories
      ? await _renderSkiaDigitSprites(
          chars: smallDigitsOnly,
          cellWidth: isUltra3 ? 10 : smallCellW,
          cellHeight: isUltra3 ? 19 : smallCellH,
          fontSize: isUltra3 ? 16.0 : smallFontSize,
          color: isUltra3
              ? Colors.white
              : (isUltraPro
                  ? const Color(0xFFFF2D55)
                  : (isActivityDigital
                      ? const Color(0xFFFF383C)
                      : const Color(0xFFFACC15))),
          weight: isUltra3 ? FontWeight.w800 : metricWeight,
          monospace: isMono,
          outline: isPhoto,
        )
      : null;

  final layoutSpec = _layoutForStyle(spec);
  final weekdaySprites = (spec.showDate && layoutSpec.weekdayX != null)
      ? await _renderSkiaDigitSprites(
          chars: const ['DOM', 'SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB'],
          cellWidth: isUltra3 ? 44 : (isUltraPro ? 44 : (isHdModular ? 48 : 32)),
          cellHeight: isUltra3 ? 18 : (isUltraPro ? 18 : (isHdModular ? 22 : 16)),
          fontSize: isUltra3 ? 13.5 : (isUltraPro ? 15.5 : (isHdModular ? 20.0 : 11.5)),
          color: isUltra3 ? Colors.white : spec.accent,
          weight: isUltra3 ? FontWeight.w700 : FontWeight.w800,
          monospace: isMono,
          outline: isPhoto,
        )
      : null;

  final activityAnimation = isActivityDigital
      ? await _renderActivityRingsAnimation()
      : (isUltraPro ? await _renderUltraProWaveAnimation(spec.accent) : null);

  final batteryGauge = isUltra3
      ? await _renderUltra3BatteryHorseshoe(spec.accent)
      : (isUltraPro ? await _renderUltraProBatteryRing() : null);

  return BcsDialFile.buildPhotoClockDial(
    backgroundFmt1Bytes: bgFmt1,
    backgroundFmt0Bytes: bgFmt0,
    backgroundJpeg240x294: bgJpeg,
    previewFmt1Bytes: previewFmt1,
    previewWidth: previewWidth,
    previewHeight: previewHeight,
    clockArgbColor: (isUltraPro || isUltra3)
        ? spec.secondary.toARGB32()
        : spec.accent.toARGB32(),
    minuteArgbColor: spec.secondary.toARGB32(),
    analog: spec.analog,
    showDate: spec.showDate,
    showSeconds: spec.showSeconds,
    showBattery: spec.showBattery,
    showSteps: spec.showSteps,
    showHeartRate: spec.showHeartRate,
    showCalories: spec.showCalories,
    digitOutline: isPhoto,
    customHourDigits: hourDigits,
    customMinuteDigits: minDigits,
    customSecondDigits: secondDigits,
    customDateSmallDigits: dateSmallDigits,
    customAccentSmallDigits: accentSmallDigits,
    customBatterySmallDigits: batterySmallDigits,
    customHrSmallDigits: hrSmallDigits,
    customCalSmallDigits: calSmallDigits,
    customWeekdaySprites: weekdaySprites,
    customHourHand: hourHand,
    customMinuteHand: minHand,
    customSecondHand: secHand,
    customAnimation: activityAnimation,
    customBatteryGauge: batteryGauge,
    touchHotspots: _touchHotspotsForStyle(spec),
    customLayout: layoutSpec,
    versionStamp: stamp,
  );
}

class _FieldProbeBgPainter extends CustomPainter {
  final List<int> fields;
  const _FieldProbeBgPainter(this.fields);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240.0, size.height / 294.0);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 294),
      Paint()..color = const Color(0xFF000000),
    );

    void drawLabel(String text, Offset pos, Color color, double fs) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: fs,
            fontWeight: FontWeight.w800,
            fontFamily: 'monospace',
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos);
    }

    drawLabel('PROBE t=0x02', const Offset(62, 10), const Color(0xFF38BDF8), 14);

    for (var i = 0; i < fields.length && i < 12; i++) {
      final col = i % 2;
      final row = i ~/ 2;
      final x = 8.0 + col * 116.0;
      final y = 30.0 + row * 42.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 108, 36),
          const Radius.circular(8),
        ),
        Paint()..color = const Color(0xFF141820),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 108, 36),
          const Radius.circular(8),
        ),
        Paint()
          ..color = const Color(0xFF2B3445)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      final hex = fields[i].toRadixString(16).toUpperCase().padLeft(2, '0');
      drawLabel(hex, Offset(x + 8, y + 11), const Color(0xFFFACC15), 14);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FieldProbeBgPainter oldDelegate) => false;
}

/// Exporta um mostrador diagnóstico `240x294` que exibe 12 campos `t=0x02`
/// (`0x02, 0x04..0x07, 0x09..0x0F`) para identificar no Ultra5 qual código
/// retorna temperatura/clima nativo.
Future<Uint8List> exportFieldProbeBcsDialBin({
  int previewWidth = 160,
  int previewHeight = 189,
}) async {
  const fields = [
    0x02,
    0x04,
    0x05,
    0x06,
    0x07,
    0x09,
    0x0A,
    0x0B,
    0x0C,
    0x0D,
    0x0E,
    0x0F,
  ];
  final now = DateTime.now();
  final stamp = '${now.year}'
      '${now.month.toString().padLeft(2, '0')}'
      '${now.day.toString().padLeft(2, '0')}'
      '${now.hour.toString().padLeft(2, '0')}'
      '${now.minute.toString().padLeft(2, '0')}'
      '${now.second.toString().padLeft(2, '0')}';

  final bgRgba = await _renderPainterRgba(
    painter: const _FieldProbeBgPainter(fields),
    width: 240,
    height: 294,
    supersample: 2,
  );
  final bgFmt1 = BcsDialFile.encodeFmt1FromRgba(
    width: 240,
    height: 294,
    rgbaBytes: bgRgba,
    alphaThreshold: 0,
    dither: false,
  );
  final prevRgba = await _renderPainterRgba(
    painter: const _FieldProbeBgPainter(fields),
    width: previewWidth,
    height: previewHeight,
    supersample: 1,
  );
  final previewFmt1 = BcsDialFile.encodeFmt1FromRgba(
    width: previewWidth,
    height: previewHeight,
    rgbaBytes: prevRgba,
    alphaThreshold: 0,
    dither: false,
  );
  final digits = await _renderSkiaDigitSprites(
    chars: const ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'],
    cellWidth: 11,
    cellHeight: 20,
    fontSize: 16.5,
    color: const Color(0xFF38BDF8),
    weight: FontWeight.w800,
    monospace: true,
    outline: false,
  );

  return BcsDialFile.buildFieldProbeDial(
    backgroundFmt1Bytes: bgFmt1,
    digitSprites: digits,
    previewFmt1Bytes: previewFmt1,
    previewWidth: previewWidth,
    previewHeight: previewHeight,
    fields: fields,
    versionStamp: stamp,
  );
}
