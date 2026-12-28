import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Parser e gerador do formato de Smartfaces `BCSDIAL` (Ultra5 / NJJ).
///
/// Widgets nativos validados em capturas reais do Ultra5 (`NJ-FAP-2.0.4`):
/// - `type=0x0C` / `0x00`: Background (`fmt=3` JPEG 240x294 ou `fmt=0` RGB565)
/// - `type=0x01`: Tempo/Data (`f=0x01` HH:MM, `f=0x02` HH, `f=0x03` MM, `f=0x04` SS, `f=0x07` DD/MM, `f=0x09` DD)
/// - `type=0x02`: Saúde/Sistema (`f=0x00` Passos, `f=0x01` Kcal, `f=0x03` BPM, `f=0x08` Bateria %, `f=0x0A` Temperatura °C)
/// - `type=0x08`: Miniatura Preview (`160x189` em `fmt=1`)
class BcsDialImageEntry {
  final int index;
  final int width;
  final int height;
  final int relOffset;
  final int format;

  const BcsDialImageEntry({
    required this.index,
    required this.width,
    required this.height,
    required this.relOffset,
    required this.format,
  });
}

enum DialClockPosition { top, center, bottom }

enum DialClockLayout { stacked, inline }

enum DialPresetStyle {
  ultra3,
  ultraPro,
  modularUltra,
  wayfinder,
  california,
  chronographPro,
  meridian,
  metropolitan,
  activityDigital,
  solarDial,
  fluxWatch,
  nikeDigital,
  garminTactical,
  gshockRetro,
  galaxyUltra,
  amazfitTrex,
  numeralsDuo,
  cyberHud,
  minimalOled,
  midnightGold,
  nightOps,
  photo,
}

/// Coordenadas exatas dos widgets nativos no display `240x294` do Ultra5.
class DialWidgetLayoutSpec {
  final int hourX;
  final int hourY;
  final int minX;
  final int minY;
  final int secX;
  final int secY;
  final int? weekdayX;
  final int? weekdayY;
  final int dateX;
  final int dateY;
  final int batteryX;
  final int batteryY;
  final int batteryW;
  final int batteryAlign; // 0=esq, 1=centro, 2=dir (validado no hardware Ultra5)
  final int stepsX;
  final int stepsY;
  final int stepsW;
  final int stepsAlign;
  final int hrX;
  final int hrY;
  final int hrW;
  final int hrAlign;
  final int calX;
  final int calY;
  final int calW;
  final int calAlign;
  final int? tempX;
  final int? tempY;
  final int tempW;
  final int tempAlign;

  const DialWidgetLayoutSpec({
    required this.hourX,
    required this.hourY,
    required this.minX,
    required this.minY,
    this.secX = 186,
    this.secY = 130,
    this.weekdayX,
    this.weekdayY,
    this.dateX = 24,
    this.dateY = 22,
    this.batteryX = 166,
    this.batteryY = 22,
    this.batteryW = 36,
    this.batteryAlign = 1,
    this.stepsX = 16,
    this.stepsY = 242,
    this.stepsW = 65,
    this.stepsAlign = 2,
    this.hrX = 87,
    this.hrY = 242,
    this.hrW = 65,
    this.hrAlign = 2,
    this.calX = 158,
    this.calY = 242,
    this.calW = 65,
    this.calAlign = 2,
    this.tempX,
    this.tempY,
    this.tempW = 40,
    this.tempAlign = 1,
  });
}

/// Conjunto de sprites pré-renderizados (ex.: via Skia TextPainter) para `fmt=1`.
class CustomDigitSpriteSet {
  final int width;
  final int height;
  final List<Uint8List> glyphsFmt1; // 10 dígitos (0..9) ou 11 (0..9 + '/')

  const CustomDigitSpriteSet({
    required this.width,
    required this.height,
    required this.glyphsFmt1,
  });
}

/// Ponteiro analógico pré-renderizado no formato nativo `fmt=8` (`[A, HI, LO]`).
class CustomHandSprite {
  final int width;
  final int height;
  final Uint8List fmt8Bytes;

  const CustomHandSprite({
    required this.width,
    required this.height,
    required this.fmt8Bytes,
  });
}

/// Animação nativa por sprites (`type=0x04`) em `fmt=1` (validada em dials oficiais do Ultra5).
class CustomAnimationSpriteSet {
  final int x;
  final int y;
  final int width;
  final int height;
  final int speed; // byte 14 do widget (0x03..0x06)
  final List<Uint8List> framesFmt1;

  const CustomAnimationSpriteSet({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.framesFmt1,
    this.speed = 0x06,
  });
}

/// Área interativa de toque nativa (`type=0x0A`, `idx=0xFF`, `b15=action`)
/// validada em 71 mostradores oficiais do Ultra5 (`NJ-FAP-2.0.4`).
class DialTouchHotspot {
  static const int actionActivity = 0x02; // Passos / Kcal / Atividade
  static const int actionHeartRate = 0x04; // Batimentos Cardíacos (BPM)
  static const int actionSleep = 0x08; // Sono
  static const int actionWeather = 0x09; // Clima
  static const int actionBattery = 0x1E; // Bateria / Status

  final int x;
  final int y;
  final int width;
  final int height;
  final int action;

  const DialTouchHotspot({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.action,
  });
}

/// Medidor nativo de bateria em 5 níveis (`type=0x03, f=0x06, cnt=5`, `fmt=1`)
/// validado em `167757934194309.bin` e `167843316430635.bin`.
class CustomBatteryGaugeSet {
  final int x;
  final int y;
  final int width;
  final int height;
  final List<Uint8List> levelSpritesFmt1; // 5 sprites: 0%, 25%, 50%, 75%, 100%

  const CustomBatteryGaugeSet({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.levelSpritesFmt1,
  });
}

class BcsDialFile {
  static const int widgetTableOffset = 0x100;
  static const int flashBlockSize = 16384; // 16 KB (BC 72 03)
  static const int bleChunkPayloadSize = 230; // ceil(fileSize / 230) em BC C8 03

  final String magic;
  final int widgetTableSize;
  final int imageTableSize;
  final List<BcsDialImageEntry> images;
  final Uint8List rawBytes;

  const BcsDialFile({
    required this.magic,
    required this.widgetTableSize,
    required this.imageTableSize,
    required this.images,
    required this.rawBytes,
  });

  int get dataBaseOffset => widgetTableOffset + widgetTableSize + imageTableSize;
  int get fileSize => rawBytes.length;
  int get flashBlocksRequired => (fileSize + flashBlockSize - 1) ~/ flashBlockSize;
  int get blePacketsRequired =>
      (fileSize + bleChunkPayloadSize - 1) ~/ bleChunkPayloadSize;

  static int _u16le(Uint8List b, int off) => b[off] | (b[off + 1] << 8);
  static int _u32le(Uint8List b, int off) =>
      b[off] | (b[off + 1] << 8) | (b[off + 2] << 16) | (b[off + 3] << 24);
  static void _setU16le(Uint8List b, int off, int v) {
    b[off] = v & 0xFF;
    b[off + 1] = (v >> 8) & 0xFF;
  }

  static void _setU32le(Uint8List b, int off, int v) {
    b[off] = v & 0xFF;
    b[off + 1] = (v >> 8) & 0xFF;
    b[off + 2] = (v >> 16) & 0xFF;
    b[off + 3] = (v >> 24) & 0xFF;
  }

  static int argbToRgb565(int argb) {
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    return ((r & 0xF8) << 8) | ((g & 0xFC) << 3) | (b >> 3);
  }

  static BcsDialFile? tryParse(Uint8List bytes) {
    if (bytes.length < 0x120) return null;
    final headerMagic = ascii.decode(bytes.sublist(0, 7), allowInvalid: true);
    if (headerMagic != 'BCSDIAL') return null;

    final footer = ascii.decode(
      bytes.sublist(bytes.length - 4),
      allowInvalid: true,
    );
    if (footer != 'BCBC') return null;

    final zeroIdx = bytes.indexOf(0);
    final magicStr = ascii.decode(
      bytes.sublist(0, zeroIdx > 0 && zeroIdx < 32 ? zeroIdx : 21),
      allowInvalid: true,
    );

    final widgetTblSize = _u32le(bytes, 0x22);
    final imageTblSize = _u32le(bytes, 0x26);
    final imgTableStart = widgetTableOffset + widgetTblSize;
    final dataBase = imgTableStart + imageTblSize;
    if (dataBase >= bytes.length - 4 || imageTblSize % 12 != 0) {
      return null;
    }

    final count = imageTblSize ~/ 12;
    final imgs = <BcsDialImageEntry>[];
    for (var i = 0; i < count; i++) {
      final off = imgTableStart + i * 12;
      imgs.add(
        BcsDialImageEntry(
          index: i,
          width: _u16le(bytes, off),
          height: _u16le(bytes, off + 2),
          relOffset: _u32le(bytes, off + 4),
          format: _u32le(bytes, off + 8),
        ),
      );
    }

    return BcsDialFile(
      magic: magicStr,
      widgetTableSize: widgetTblSize,
      imageTableSize: imageTblSize,
      images: imgs,
      rawBytes: bytes,
    );
  }

  Uint8List? extractJpeg(int imageIndex) {
    if (imageIndex < 0 || imageIndex >= images.length) return null;
    final entry = images[imageIndex];
    final absOff = dataBaseOffset + entry.relOffset;
    if (absOff + 6 >= rawBytes.length - 4) return null;
    if (rawBytes[absOff + 4] != 0xFF || rawBytes[absOff + 5] != 0xD8) {
      return null;
    }
    final jpgLen = (rawBytes[absOff + 2] << 8) | rawBytes[absOff + 3];
    if (absOff + 4 + jpgLen > rawBytes.length - 4) return null;
    return Uint8List.fromList(
      rawBytes.sublist(absOff + 4, absOff + 4 + jpgLen),
    );
  }

  static Uint8List wrapJpegBlock(Uint8List jpegBytes) {
    if (jpegBytes.length < 4 ||
        jpegBytes[0] != 0xFF ||
        jpegBytes[1] != 0xD8 ||
        jpegBytes.length > 0xFFFF) {
      throw const FormatException('JPEG inválido ou maior que 65535 bytes.');
    }
    final unaligned = 4 + jpegBytes.length;
    final aligned = (unaligned + 3) & ~3;
    final out = Uint8List(aligned);
    out[0] = 0x00;
    out[1] = 0x00;
    out[2] = (jpegBytes.length >> 8) & 0xFF;
    out[3] = jpegBytes.length & 0xFF;
    out.setRange(4, 4 + jpegBytes.length, jpegBytes);
    return out;
  }

  static const List<List<int>> _bayer4x4 = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
  ];

  static int _rgbaToRgb565Dithered(int r, int g, int b, int x, int y, bool dither) {
    if (dither && !((r == 0 && g == 0 && b == 0) || (r == 255 && g == 255 && b == 255))) {
      // Dithering ordenado Bayer 4x4 suave: elimina banding em gradientes RGB565
      // preservando preto puro (#000000) e branco puro (#FFFFFF) intactos para RLE.
      final o = (_bayer4x4[y & 3][x & 3] / 16.0) - 0.5;
      if (r > 0 && r < 255) r = (r + (o * 7.0).round()).clamp(0, 255);
      if (g > 0 && g < 255) g = (g + (o * 3.5).round()).clamp(0, 255);
      if (b > 0 && b < 255) b = (b + (o * 7.0).round()).clamp(0, 255);
    }
    return ((r & 0xF8) << 8) | ((g & 0xFC) << 3) | (b >> 3);
  }

  /// Codifica imagem RGBA (`width * height * 4` bytes) em `fmt=0` (RGB565 bruto big-endian,
  /// sem perda e sem decodificador JPEG — usado em mostradores estáticos oficiais do Ultra5).
  static Uint8List encodeFmt0FromRgba({
    required int width,
    required int height,
    required Uint8List rgbaBytes,
    bool dither = false,
  }) {
    final out = Uint8List(width * height * 2);
    var dst = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final src = (y * width + x) * 4;
        final rgb = _rgbaToRgb565Dithered(
          rgbaBytes[src],
          rgbaBytes[src + 1],
          rgbaBytes[src + 2],
          x,
          y,
          dither,
        );
        out[dst++] = (rgb >> 8) & 0xFF;
        out[dst++] = rgb & 0xFF;
      }
    }
    return out;
  }

  /// Codifica imagem RGBA (`width * height * 4` bytes, **straight alpha**) em `fmt=1`
  /// nativo do Ultra5 com suporte completo aos 4 opcodes do decodificador hardware:
  /// - `0x03` = transparente
  /// - `0x01` = run sólido opaco
  /// - `0x00` = run literal opaco
  /// - `0x02` = run anti-aliased por pixel (`[0x02, cnt, rgb565_hi, rgb565_lo, t_0..t_{cnt-1}]`,
  ///   onde `t ∈ 1..99` é a transparência percentual `round((255 - alpha) * 100 / 255)` —
  ///   validado em 21.683 pixels nos 13 `.bin` oficiais do Ultra5).
  ///
  /// Quando `alphaThreshold == 0`, força imagem 100% opaca (ideal para fundos `240x294`).
  static Uint8List encodeFmt1FromRgba({
    required int width,
    required int height,
    required Uint8List rgbaBytes,
    int alphaThreshold = 64,
    int matteArgb = 0xFF05070A,
    bool useHardwareAlpha = true,
    bool dither = false,
  }) {
    // Modo totalmente opaco (fundo 240x294 sem perda)
    if (alphaThreshold <= 0) {
      return encodeFmt1ColorImage(
        width: width,
        height: height,
        pixelRgb565OrNull: (x, y) {
          final idx = (y * width + x) * 4;
          return _rgbaToRgb565Dithered(
            rgbaBytes[idx],
            rgbaBytes[idx + 1],
            rgbaBytes[idx + 2],
            x,
            y,
            dither,
          );
        },
      );
    }

    // Modo legado com matte fixo (quando hardware alpha for desabilitado)
    if (!useHardwareAlpha) {
      final mr = (matteArgb >> 16) & 0xFF;
      final mg = (matteArgb >> 8) & 0xFF;
      final mb = matteArgb & 0xFF;

      return encodeFmt1ColorImage(
        width: width,
        height: height,
        pixelRgb565OrNull: (x, y) {
          final idx = (y * width + x) * 4;
          final a = rgbaBytes[idx + 3];
          if (a < alphaThreshold) return null;
          int r = rgbaBytes[idx];
          int g = rgbaBytes[idx + 1];
          int b = rgbaBytes[idx + 2];
          if (a < 250) {
            final inv = 255 - a;
            r = (r * a + mr * inv) ~/ 255;
            g = (g * a + mg * inv) ~/ 255;
            b = (b * a + mb * inv) ~/ 255;
          }
          return _rgbaToRgb565Dithered(r, g, b, x, y, dither);
        },
      );
    }

    // Modo HD com op=0x02 nativo (anti-aliasing real 1..99% sem halo preto nem serrilhado)
    final rowEnds = <int>[];
    final body = BytesBuilder(copy: false);
    var cursor = 0;

    // Classifica cada pixel da linha:
    // t == 100 -> transparente (op=3)
    // t == 0   -> opaco (op=1 ou op=0)
    // 1..99    -> borda suave anti-aliased (op=2)
    final rowT = Uint8List(width);
    final rowRgb = Uint16List(width);

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final idx = (y * width + x) * 4;
        final a = rgbaBytes[idx + 3];
        if (a <= 2) {
          rowT[x] = 100;
          rowRgb[x] = 0;
        } else {
          final t = a >= 253 ? 0 : (((255 - a) * 100 + 127) ~/ 255).clamp(1, 99);
          rowT[x] = t;
          rowRgb[x] = _rgbaToRgb565Dithered(
            rgbaBytes[idx],
            rgbaBytes[idx + 1],
            rgbaBytes[idx + 2],
            x,
            y,
            dither && t == 0,
          );
        }
      }

      var x = 0;
      while (x < width) {
        final t = rowT[x];
        if (t == 100) {
          var run = 1;
          while (x + run < width && run < 255 && rowT[x + run] == 100) {
            run++;
          }
          body.add([0x03, run]);
          cursor += 2;
          x += run;
        } else if (t > 0) {
          // Agrupa pixels anti-aliased consecutivos com a mesma cor RGB565
          final c = rowRgb[x];
          var run = 1;
          while (x + run < width &&
              run < 255 &&
              rowT[x + run] > 0 &&
              rowT[x + run] < 100 &&
              rowRgb[x + run] == c) {
            run++;
          }
          body.add([0x02, run, (c >> 8) & 0xFF, c & 0xFF]);
          for (var k = 0; k < run; k++) {
            body.addByte(rowT[x + k]);
          }
          cursor += 4 + run;
          x += run;
        } else {
          final c = rowRgb[x];
          var same = 1;
          while (x + same < width &&
              same < 255 &&
              rowT[x + same] == 0 &&
              rowRgb[x + same] == c) {
            same++;
          }
          if (same >= 3) {
            body.add([0x01, same, (c >> 8) & 0xFF, c & 0xFF]);
            cursor += 4;
            x += same;
          } else {
            final startX = x;
            var run = 1;
            while (x + run < width && run < 255 && rowT[x + run] == 0) {
              final next = rowRgb[x + run];
              if (x + run + 2 < width &&
                  rowT[x + run + 1] == 0 &&
                  rowT[x + run + 2] == 0 &&
                  rowRgb[x + run + 1] == next &&
                  rowRgb[x + run + 2] == next) {
                break;
              }
              run++;
            }
            body.add([0x00, run]);
            for (var k = 0; k < run; k++) {
              final v = rowRgb[startX + k];
              body.add([(v >> 8) & 0xFF, v & 0xFF]);
            }
            cursor += 2 + run * 2;
            x += run;
          }
        }
      }
      rowEnds.add(cursor);
    }

    final header = Uint8List(height * 3);
    for (var i = 0; i < height; i++) {
      final v = rowEnds[i];
      header[i * 3] = (v >> 16) & 0xFF;
      header[i * 3 + 1] = (v >> 8) & 0xFF;
      header[i * 3 + 2] = v & 0xFF;
    }

    return (BytesBuilder(copy: false)
          ..add(header)
          ..add(body.toBytes()))
        .toBytes();
  }

  /// Codifica imagem RGBA (`width * height * 4` bytes) em `fmt=8` (ponteiros analógicos
  /// com canal alfa de 8 bits por pixel: `[ALPHA, RGB565_HI, RGB565_LO]`).
  static Uint8List encodeFmt8FromRgba({
    required int width,
    required int height,
    required Uint8List rgbaBytes,
  }) {
    final out = Uint8List(width * height * 3);
    var dst = 0;
    for (var i = 0; i < width * height; i++) {
      final src = i * 4;
      final r = rgbaBytes[src];
      final g = rgbaBytes[src + 1];
      final b = rgbaBytes[src + 2];
      final a = rgbaBytes[src + 3];
      final rgb = ((r & 0xF8) << 8) | ((g & 0xFC) << 3) | (b >> 3);
      out[dst++] = a;
      out[dst++] = (rgb >> 8) & 0xFF;
      out[dst++] = rgb & 0xFF;
    }
    return out;
  }

  /// Codifica imagem RGB565 com transparência no formato nativo `fmt = 1`.
  static Uint8List encodeFmt1ColorImage({
    required int width,
    required int height,
    required int? Function(int x, int y) pixelRgb565OrNull,
  }) {
    final rowEnds = <int>[];
    final body = BytesBuilder(copy: false);
    var cursor = 0;

    for (var y = 0; y < height; y++) {
      var x = 0;
      while (x < width) {
        final px = pixelRgb565OrNull(x, y);
        if (px == null) {
          var run = 1;
          while (x + run < width &&
              run < 255 &&
              pixelRgb565OrNull(x + run, y) == null) {
            run++;
          }
          body.add([0x03, run]);
          cursor += 2;
          x += run;
        } else {
          var same = 1;
          while (x + same < width &&
              same < 255 &&
              pixelRgb565OrNull(x + same, y) == px) {
            same++;
          }
          if (same >= 3) {
            body.add([0x01, same, (px >> 8) & 0xFF, px & 0xFF]);
            cursor += 4;
            x += same;
          } else {
            final runPixels = <int>[px];
            var run = 1;
            while (x + run < width && run < 255) {
              final next = pixelRgb565OrNull(x + run, y);
              if (next == null) break;
              if (x + run + 2 < width &&
                  pixelRgb565OrNull(x + run + 1, y) == next &&
                  pixelRgb565OrNull(x + run + 2, y) == next) {
                break;
              }
              runPixels.add(next);
              run++;
            }
            body.add([0x00, run]);
            for (final c in runPixels) {
              body.add([(c >> 8) & 0xFF, c & 0xFF]);
            }
            cursor += 2 + run * 2;
            x += run;
          }
        }
      }
      rowEnds.add(cursor);
    }

    final header = Uint8List(height * 3);
    for (var i = 0; i < height; i++) {
      final v = rowEnds[i];
      header[i * 3] = (v >> 16) & 0xFF;
      header[i * 3 + 1] = (v >> 8) & 0xFF;
      header[i * 3 + 2] = v & 0xFF;
    }

    return (BytesBuilder(copy: false)
          ..add(header)
          ..add(body.toBytes()))
        .toBytes();
  }

  /// Gera fundos gráficos ricos 240x294 inspirados em Apple Watch Ultra,
  /// Garmin Fenix, Casio G-Shock, Galaxy Watch Ultra, Amazfit T-Rex e Cyber HUD.
  static Uint8List generatePresetBackgroundJpeg({
    required DialPresetStyle preset,
    required int accentArgb,
    int width = 240,
    int height = 294,
  }) {
    final canvas = img.Image(width: width, height: height);
    final ar = (accentArgb >> 16) & 0xFF;
    final ag = (accentArgb >> 8) & 0xFF;
    final ab = accentArgb & 0xFF;
    final accent = img.ColorRgb8(ar, ag, ab);
    final accentDim = img.ColorRgb8(ar ~/ 3, ag ~/ 3, ab ~/ 3);

    switch (preset) {
      case DialPresetStyle.wayfinder:
        img.fill(canvas, color: img.ColorRgb8(5, 7, 10));
        // Anel externo de bússola/graus (Wayfinder Ultra)
        final cx = width ~/ 2;
        final cy = height ~/ 2;
        img.drawCircle(canvas, x: cx, y: cy, radius: 102, color: accent);
        img.drawCircle(
          canvas,
          x: cx,
          y: cy,
          radius: 88,
          color: img.ColorRgb8(42, 50, 62),
        );
        for (var i = 0; i < 60; i++) {
          final ang = i * math.pi / 30;
          final major = i % 5 == 0;
          final r1 = major ? 88 : 94;
          final r2 = 100;
          img.drawLine(
            canvas,
            x1: cx + (math.cos(ang) * r1).round(),
            y1: cy + (math.sin(ang) * r1).round(),
            x2: cx + (math.cos(ang) * r2).round(),
            y2: cy + (math.sin(ang) * r2).round(),
            color: major ? img.ColorRgb8(240, 244, 248) : accentDim,
            thickness: major ? 2 : 1,
          );
        }
        break;

      case DialPresetStyle.california:
        img.fill(canvas, color: img.ColorRgb8(11, 16, 26));
        // Moldura clássica cheia com 12 índices elegantes
        final cx = width ~/ 2;
        final cy = height ~/ 2;
        img.drawRect(
          canvas,
          x1: 8,
          y1: 8,
          x2: width - 9,
          y2: height - 9,
          color: img.ColorRgb8(46, 58, 78),
          thickness: 2,
          radius: 34,
        );
        for (var i = 0; i < 12; i++) {
          final ang = i * math.pi / 6;
          final r1 = (i % 3 == 0) ? 82 : 88;
          final r2 = 98;
          img.drawLine(
            canvas,
            x1: cx + (math.cos(ang) * r1).round(),
            y1: cy + (math.sin(ang) * r1).round(),
            x2: cx + (math.cos(ang) * r2).round(),
            y2: cy + (math.sin(ang) * r2).round(),
            color: (i % 3 == 0) ? accent : img.ColorRgb8(226, 232, 240),
            thickness: (i % 3 == 0) ? 4 : 2,
          );
        }
        break;

      case DialPresetStyle.chronographPro:
        img.fill(canvas, color: img.ColorRgb8(8, 10, 14));
        final cx = width ~/ 2;
        final cy = height ~/ 2;
        // Escala taquimétrica + 2 sub-mostradores
        img.drawCircle(
          canvas,
          x: cx,
          y: cy,
          radius: 106,
          color: img.ColorRgb8(64, 74, 90),
        );
        for (var i = 0; i < 24; i++) {
          final ang = i * math.pi / 12;
          img.drawLine(
            canvas,
            x1: cx + (math.cos(ang) * 96).round(),
            y1: cy + (math.sin(ang) * 96).round(),
            x2: cx + (math.cos(ang) * 105).round(),
            y2: cy + (math.sin(ang) * 105).round(),
            color: i % 2 == 0 ? accent : img.ColorRgb8(140, 150, 165),
            thickness: i % 2 == 0 ? 2 : 1,
          );
        }
        img.drawCircle(
          canvas,
          x: cx - 44,
          y: cy,
          radius: 26,
          color: img.ColorRgb8(46, 54, 68),
        );
        img.drawCircle(
          canvas,
          x: cx + 44,
          y: cy,
          radius: 26,
          color: img.ColorRgb8(46, 54, 68),
        );
        break;

      case DialPresetStyle.meridian:
        img.fill(canvas, color: img.ColorRgb8(3, 4, 6));
        final cx = width ~/ 2;
        final cy = height ~/ 2;
        for (var i = 0; i < 12; i++) {
          final ang = i * math.pi / 6;
          img.drawLine(
            canvas,
            x1: cx + (math.cos(ang) * 84).round(),
            y1: cy + (math.sin(ang) * 108).round(),
            x2: cx + (math.cos(ang) * 96).round(),
            y2: cy + (math.sin(ang) * 122).round(),
            color: img.ColorRgb8(235, 240, 248),
            thickness: 3,
          );
        }
        break;

      case DialPresetStyle.activityDigital:
        img.fill(canvas, color: img.ColorRgb8(4, 6, 9));
        // 3 anéis de atividade (Vermelho, Verde, Ciano) no topo esquerdo
        img.drawCircle(
          canvas,
          x: 64,
          y: 118,
          radius: 44,
          color: img.ColorRgb8(244, 63, 94),
        );
        img.drawCircle(
          canvas,
          x: 64,
          y: 118,
          radius: 33,
          color: img.ColorRgb8(163, 230, 53),
        );
        img.drawCircle(
          canvas,
          x: 64,
          y: 118,
          radius: 22,
          color: img.ColorRgb8(34, 211, 238),
        );
        img.drawLine(
          canvas,
          x1: 16,
          y1: 204,
          x2: width - 16,
          y2: 204,
          color: img.ColorRgb8(30, 38, 48),
          thickness: 2,
        );
        break;

      case DialPresetStyle.solarDial:
        // Gradiente celeste/solar (azul profundo -> horizonte dourado)
        for (var y = 0; y < height; y++) {
          final t = y / height;
          final r = (8 + (t > 0.45 ? (1 - (t - 0.55).abs() * 3).clamp(0.0, 1.0) * 130 : 0)).round();
          final g = (14 + (1 - (t - 0.5).abs() * 2.2).clamp(0.0, 1.0) * 85).round();
          final b = (36 + (1 - t) * 95).round();
          img.drawLine(
            canvas,
            x1: 0,
            y1: y,
            x2: width - 1,
            y2: y,
            color: img.ColorRgb8(r.clamp(0, 255), g.clamp(0, 255), b.clamp(0, 255)),
          );
        }
        img.drawCircle(
          canvas,
          x: width ~/ 2,
          y: 162,
          radius: 92,
          color: img.ColorRgb8(250, 204, 21),
        );
        break;

      case DialPresetStyle.fluxWatch:
        // Estilo watchOS 11 Flux: blocos geométricos vibrantes
        img.fill(canvas, color: img.ColorRgb8(8, 10, 16));
        img.fillRect(
          canvas,
          x1: 0,
          y1: 0,
          x2: width,
          y2: height ~/ 2,
          color: img.ColorRgb8(ar ~/ 2, ag ~/ 2, ab ~/ 2),
        );
        img.fillRect(
          canvas,
          x1: 0,
          y1: height ~/ 2,
          x2: width,
          y2: height,
          color: img.ColorRgb8(12, 16, 26),
        );
        break;

      case DialPresetStyle.ultra3:
      case DialPresetStyle.ultraPro:
      case DialPresetStyle.modularUltra:
        img.fill(canvas, color: img.ColorRgb8(5, 7, 10));
        // Moldura externa tática com marcações de escala
        img.drawRect(
          canvas,
          x1: 6,
          y1: 6,
          x2: width - 7,
          y2: height - 7,
          color: img.ColorRgb8(34, 42, 54),
          thickness: 2,
          radius: 34,
        );
        // Faixa de status superior (Data + Bateria)
        img.fillRect(
          canvas,
          x1: 18,
          y1: 16,
          x2: width - 18,
          y2: 48,
          color: img.ColorRgb8(16, 21, 29),
          radius: 12,
        );
        img.drawRect(
          canvas,
          x1: 18,
          y1: 16,
          x2: width - 18,
          y2: 48,
          color: accentDim,
          thickness: 1,
          radius: 12,
        );
        // 3 sub-cards de complicações na base (Passos, BPM, Kcal)
        for (var i = 0; i < 3; i++) {
          final x1 = 16 + i * 71;
          img.fillRect(
            canvas,
            x1: x1,
            y1: 214,
            x2: x1 + 65,
            y2: 274,
            color: img.ColorRgb8(16, 21, 29),
            radius: 14,
          );
          img.drawRect(
            canvas,
            x1: x1,
            y1: 214,
            x2: x1 + 65,
            y2: 274,
            color: i == 0 ? accentDim : img.ColorRgb8(34, 42, 54),
            thickness: 1,
            radius: 14,
          );
        }
        break;

      case DialPresetStyle.garminTactical:
        img.fill(canvas, color: img.ColorRgb8(7, 10, 8));
        // Régua tática superior (ticks estilo Fenix)
        for (var x = 22; x <= width - 22; x += 10) {
          final tall = (x - 22) % 30 == 0;
          img.drawLine(
            canvas,
            x1: x,
            y1: 12,
            x2: x,
            y2: tall ? 24 : 18,
            color: tall ? accent : img.ColorRgb8(52, 66, 56),
            thickness: 2,
          );
        }
        // Divisórias horizontais de telemetria
        img.drawLine(
          canvas,
          x1: 16,
          y1: 58,
          x2: width - 16,
          y2: 58,
          color: accent,
          thickness: 2,
        );
        img.drawLine(
          canvas,
          x1: 16,
          y1: 198,
          x2: width - 16,
          y2: 198,
          color: img.ColorRgb8(42, 54, 46),
          thickness: 2,
        );
        // Grade inferior 2x1
        img.drawLine(
          canvas,
          x1: width ~/ 2,
          y1: 204,
          x2: width ~/ 2,
          y2: height - 18,
          color: img.ColorRgb8(42, 54, 46),
          thickness: 1,
        );
        break;

      case DialPresetStyle.gshockRetro:
        img.fill(canvas, color: img.ColorRgb8(14, 16, 13));
        // Moldura dupla octogonal retrô G-Shock
        img.drawRect(
          canvas,
          x1: 8,
          y1: 8,
          x2: width - 9,
          y2: height - 9,
          color: img.ColorRgb8(58, 64, 54),
          thickness: 3,
          radius: 18,
        );
        img.drawRect(
          canvas,
          x1: 16,
          y1: 16,
          x2: width - 17,
          y2: height - 17,
          color: accent,
          thickness: 2,
          radius: 12,
        );
        // Painel LCD interno estilo relógio digital clássico
        img.fillRect(
          canvas,
          x1: 22,
          y1: 64,
          x2: width - 22,
          y2: 196,
          color: img.ColorRgb8(24, 30, 22),
          radius: 8,
        );
        img.drawLine(
          canvas,
          x1: 22,
          y1: 206,
          x2: width - 22,
          y2: 206,
          color: img.ColorRgb8(58, 64, 54),
          thickness: 2,
        );
        break;

      case DialPresetStyle.galaxyUltra:
        img.fill(canvas, color: img.ColorRgb8(6, 8, 14));
        // Arco esportivo superior + 3 círculos de complicações
        img.drawCircle(
          canvas,
          x: width ~/ 2,
          y: 128,
          radius: 106,
          color: img.ColorRgb8(26, 33, 46),
        );
        for (var i = 0; i < 3; i++) {
          final cx = 48 + i * 72;
          img.fillCircle(
            canvas,
            x: cx,
            y: 244,
            radius: 30,
            color: img.ColorRgb8(16, 21, 30),
          );
          img.drawCircle(
            canvas,
            x: cx,
            y: 244,
            radius: 30,
            color: i == 1 ? accent : img.ColorRgb8(42, 52, 68),
          );
        }
        break;

      case DialPresetStyle.amazfitTrex:
        img.fill(canvas, color: img.ColorRgb8(11, 13, 16));
        // Faixas diagonais/laterais industriais
        img.fillRect(
          canvas,
          x1: 10,
          y1: 22,
          x2: 19,
          y2: height - 22,
          color: accent,
          radius: 4,
        );
        img.fillRect(
          canvas,
          x1: 28,
          y1: 210,
          x2: width - 16,
          y2: 274,
          color: img.ColorRgb8(20, 24, 30),
          radius: 12,
        );
        img.drawRect(
          canvas,
          x1: 28,
          y1: 210,
          x2: width - 16,
          y2: 274,
          color: accentDim,
          thickness: 2,
          radius: 12,
        );
        break;

      case DialPresetStyle.cyberHud:
        img.fill(canvas, color: img.ColorRgb8(8, 6, 18));
        // Grade sutil cyberpunk + barras neon
        for (var y = 24; y < height; y += 28) {
          img.drawLine(
            canvas,
            x1: 12,
            y1: y,
            x2: width - 12,
            y2: y,
            color: img.ColorRgb8(20, 16, 40),
            thickness: 1,
          );
        }
        img.drawRect(
          canvas,
          x1: 12,
          y1: 14,
          x2: width - 12,
          y2: 52,
          color: accent,
          thickness: 2,
          radius: 6,
        );
        img.drawRect(
          canvas,
          x1: 12,
          y1: 212,
          x2: width - 12,
          y2: 278,
          color: img.ColorRgb8(180, 40, 120),
          thickness: 2,
          radius: 6,
        );
        break;

      case DialPresetStyle.numeralsDuo:
        for (var y = 0; y < height; y++) {
          for (var x = 0; x < width; x++) {
            final dx = (x - width / 2) / (width / 2);
            final dy = (y - height / 2) / (height / 2);
            final dist = (dx * dx + dy * dy).clamp(0.0, 1.0);
            final glow = (1.0 - dist) * 0.18;
            canvas.setPixelRgb(
              x,
              y,
              (8 + ar * glow).round().clamp(0, 255),
              (10 + ag * glow).round().clamp(0, 255),
              (16 + ab * glow).round().clamp(0, 255),
            );
          }
        }
        break;

      case DialPresetStyle.midnightGold:
        img.fill(canvas, color: img.ColorRgb8(10, 9, 7));
        // Anel executivo dourado com marcadores de hora
        final cx = width ~/ 2;
        final cy = height ~/ 2;
        for (var i = 0; i < 12; i++) {
          final ang = i * math.pi / 6;
          final x1 = cx + (math.cos(ang) * 100).round();
          final y1 = cy + (math.sin(ang) * 124).round();
          final x2 = cx + (math.cos(ang) * 109).round();
          final y2 = cy + (math.sin(ang) * 135).round();
          img.drawLine(
            canvas,
            x1: x1.clamp(0, width - 1),
            y1: y1.clamp(0, height - 1),
            x2: x2.clamp(0, width - 1),
            y2: y2.clamp(0, height - 1),
            color: accent,
            thickness: 2,
          );
        }
        break;

      case DialPresetStyle.metropolitan:
      case DialPresetStyle.nikeDigital:
      case DialPresetStyle.minimalOled:
      case DialPresetStyle.nightOps:
      case DialPresetStyle.photo:
        img.fill(canvas, color: img.ColorRgb8(4, 5, 7));
        if (preset == DialPresetStyle.nightOps) {
          img.drawRect(
            canvas,
            x1: 10,
            y1: 10,
            x2: width - 11,
            y2: height - 11,
            color: img.ColorRgb8(70, 14, 16),
            thickness: 1,
            radius: 30,
          );
        }
        break;
    }

    return Uint8List.fromList(
      img.encodeJpg(canvas, quality: 86, chroma: img.JpegChroma.yuv420),
    );
  }

  static Uint8List buildRoundedPreviewFromJpeg(
    Uint8List jpeg240x294, {
    int prevW = 160,
    int prevH = 189,
  }) {
    final decoded = img.decodeJpg(jpeg240x294);
    if (decoded == null) {
      throw const FormatException('JPEG inválido para preview.');
    }
    final thumb = img.copyResize(decoded, width: prevW, height: prevH);
    const radius = 26;
    bool inside(int x, int y) {
      final dx = x < radius
          ? radius - x
          : (x >= prevW - radius ? x - (prevW - radius - 1) : 0);
      final dy = y < radius
          ? radius - y
          : (y >= prevH - radius ? y - (prevH - radius - 1) : 0);
      return dx * dx + dy * dy <= radius * radius;
    }

    return encodeFmt1ColorImage(
      width: prevW,
      height: prevH,
      pixelRgb565OrNull: (x, y) {
        if (!inside(x, y)) return null;
        final p = thumb.getPixel(x, y);
        return ((p.r.toInt() & 0xF8) << 8) |
            ((p.g.toInt() & 0xFC) << 3) |
            (p.b.toInt() >> 3);
      },
    );
  }

  /// Renderiza glifo `0..9`, `10` ('/' ou ':') em `fmt = 1`.
  static Uint8List _renderGlyphFmt1({
    required int glyphIndex,
    required int width,
    required int height,
    required int stroke,
    required int fillRgb565,
    bool colonForTen = false,
    bool outline = true,
  }) {
    const segMap = <List<bool>>[
      [true, true, true, false, true, true, true], // 0
      [false, false, true, false, false, true, false], // 1
      [true, false, true, true, true, false, true], // 2
      [true, false, true, true, false, true, true], // 3
      [false, true, true, true, false, true, false], // 4
      [true, true, false, true, false, true, true], // 5
      [true, true, false, true, true, true, true], // 6
      [true, false, true, false, false, true, false], // 7
      [true, true, true, true, true, true, true], // 8
      [true, true, true, true, false, true, true], // 9
    ];

    final pad = outline ? 2 : 1;
    final midY = (height - stroke) ~/ 2;

    bool isFill(int x, int y) {
      if (x < 0 || y < 0 || x >= width || y >= height) return false;
      if (glyphIndex == 10) {
        if (colonForTen) {
          final cx = width ~/ 2;
          final r = (stroke ~/ 2).clamp(2, 4);
          final dy1 = (y - height * 32 ~/ 100).abs();
          final dy2 = (y - height * 68 ~/ 100).abs();
          return (x - cx).abs() <= r && (dy1 <= r || dy2 <= r);
        }
        final expectedX = width - 3 - ((y * (width - 6)) ~/ height);
        return (x - expectedX).abs() <= (stroke ~/ 2).clamp(1, 3) &&
            y >= pad + 1 &&
            y < height - pad - 1;
      }
      final segs = segMap[glyphIndex.clamp(0, 9)];
      final inner = stroke ~/ 2;
      if (segs[0] &&
          y >= pad &&
          y < pad + stroke &&
          x >= pad + inner &&
          x < width - pad - inner) {
        return true;
      }
      if (segs[3] &&
          y >= midY &&
          y < midY + stroke &&
          x >= pad + inner &&
          x < width - pad - inner) {
        return true;
      }
      if (segs[6] &&
          y >= height - pad - stroke &&
          y < height - pad &&
          x >= pad + inner &&
          x < width - pad - inner) {
        return true;
      }
      if (segs[1] &&
          x >= pad &&
          x < pad + stroke &&
          y >= pad + inner &&
          y < midY + stroke ~/ 2) {
        return true;
      }
      if (segs[2] &&
          x >= width - pad - stroke &&
          x < width - pad &&
          y >= pad + inner &&
          y < midY + stroke ~/ 2) {
        return true;
      }
      if (segs[4] &&
          x >= pad &&
          x < pad + stroke &&
          y >= midY + stroke ~/ 2 &&
          y < height - pad - inner) {
        return true;
      }
      if (segs[5] &&
          x >= width - pad - stroke &&
          x < width - pad &&
          y >= midY + stroke ~/ 2 &&
          y < height - pad - inner) {
        return true;
      }
      return false;
    }

    const outlineRgb565 = 0x0841;

    return encodeFmt1ColorImage(
      width: width,
      height: height,
      pixelRgb565OrNull: (x, y) {
        if (isFill(x, y)) return fillRgb565;
        if (outline) {
          for (var dy = -1; dy <= 1; dy++) {
            for (var dx = -1; dx <= 1; dx++) {
              if (dx == 0 && dy == 0) continue;
              if (isFill(x + dx, y + dy)) return outlineRgb565;
            }
          }
        }
        return null;
      },
    );
  }

  /// Codifica um ponteiro analógico no formato nativo `fmt = 8` (`[ALPHA, RGB565_HI, RGB565_LO]` por pixel),
  /// validado em `175877464468998.bin` (`type=0x05/0x06/0x07`).
  static Uint8List encodeFmt8Hand({
    required int width,
    required int height,
    required int rgb565Color,
    required int bodyWidth,
  }) {
    final hi = (rgb565Color >> 8) & 0xFF;
    final lo = rgb565Color & 0xFF;
    final out = Uint8List(width * height * 3);
    final cx = (width - 1) / 2.0;
    final half = bodyWidth / 2.0;

    var idx = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final dx = (x - cx).abs();
        // Ponta afinada nos primeiros 6 pixels
        final maxHalf = y < 6 ? half * (y + 1) / 6.0 : half;
        final opaque = dx <= maxHalf;
        out[idx++] = opaque ? 0xFF : 0x00;
        out[idx++] = hi;
        out[idx++] = lo;
      }
    }
    return out;
  }

  /// Gera um `.bin` BCSDIAL rico (digital ou analógico nativo) com complicações reais do Ultra5:
  /// - Fundo `240x294` JPEG (`fmt=3`)
  /// - Digital (`HH` + `MM` + `SS` opcional) OU Analógico nativo (`t=0x05/0x06/0x07` em `fmt=8`)
  /// - Data `DD/MM` (`t=0x01 f=0x07`), Bateria % (`t=0x02 f=0x08`), Passos (`t=0x02 f=0x00`), BPM (`t=0x02 f=0x01`), Kcal (`t=0x02 f=0x03`)
  /// - Miniatura `160x189` (`t=0x08`)
  static Uint8List buildPhotoClockDial({
    Uint8List? backgroundJpeg240x294,
    Uint8List? backgroundFmt1Bytes,
    Uint8List? backgroundFmt0Bytes,
    Uint8List? previewFmt1Bytes,
    int previewWidth = 160,
    int previewHeight = 189,
    int clockArgbColor = 0xFFFFFFFF,
    int? minuteArgbColor,
    DialClockPosition position = DialClockPosition.center,
    DialClockLayout layout = DialClockLayout.stacked,
    bool analog = false,
    bool showDate = true,
    bool showSeconds = false,
    bool showBattery = false,
    bool showSteps = false,
    bool showHeartRate = false,
    bool showCalories = false,
    bool digitOutline = true,
    CustomDigitSpriteSet? customHourDigits,
    CustomDigitSpriteSet? customMinuteDigits,
    CustomDigitSpriteSet? customSecondDigits,
    CustomDigitSpriteSet? customSmallDigits,
    CustomDigitSpriteSet? customDateSmallDigits,
    CustomDigitSpriteSet? customAccentSmallDigits,
    CustomDigitSpriteSet? customBatterySmallDigits,
    CustomDigitSpriteSet? customHrSmallDigits,
    CustomDigitSpriteSet? customCalSmallDigits,
    CustomDigitSpriteSet? customTempSmallDigits,
    CustomDigitSpriteSet? customWeekdaySprites, // 7 sprites: DOM..SÁB
    CustomHandSprite? customHourHand,
    CustomHandSprite? customMinuteHand,
    CustomHandSprite? customSecondHand,
    CustomAnimationSpriteSet? customAnimation,
    CustomBatteryGaugeSet? customBatteryGauge,
    List<DialTouchHotspot>? touchHotspots,
    DialWidgetLayoutSpec? customLayout,
    String versionStamp = '20261220083000',
  }) {
    late final (int w, int h, int fmt, Uint8List data) bgEntry;
    late final int bgWidgetType;
    if (backgroundFmt1Bytes != null) {
      bgEntry = (240, 294, 1, backgroundFmt1Bytes);
      bgWidgetType = 0x00;
    } else if (backgroundFmt0Bytes != null) {
      bgEntry = (240, 294, 0, backgroundFmt0Bytes);
      bgWidgetType = 0x00;
    } else if (backgroundJpeg240x294 != null) {
      bgEntry = (240, 294, 3, wrapJpegBlock(backgroundJpeg240x294));
      bgWidgetType = 0x0C;
    } else {
      throw ArgumentError('Informe backgroundFmt1Bytes, backgroundFmt0Bytes ou backgroundJpeg240x294.');
    }

    final hourRgb = argbToRgb565(clockArgbColor);
    final minRgb = argbToRgb565(minuteArgbColor ?? clockArgbColor);
    final separateMinDigits = !analog &&
        ((customMinuteDigits != null) ||
            (minuteArgbColor != null && minRgb != hourRgb));

    final hasComplications =
        showSteps || showHeartRate || showCalories || showBattery;

    final int digitW = customHourDigits?.width ??
        (layout == DialClockLayout.inline
            ? 34
            : (hasComplications ? 36 : 42));
    final int digitH = customHourDigits?.height ??
        (layout == DialClockLayout.inline
            ? 50
            : (hasComplications ? 52 : 62));
    final int stroke = layout == DialClockLayout.inline ? 6 : 7;

    final imgSpecs = <(int w, int h, int fmt, Uint8List data)>[bgEntry];

    // Imagens de relógio: Analógico (3 ponteiros fmt=8) OU Digital (dígitos fmt=1)
    int hourImgStart = 1;
    int minImgStart = 1;
    int hourHandIdx = -1;
    int minHandIdx = -1;
    int secHandIdx = -1;
    int hourHandW = 12, hourHandH = 56;
    int minHandW = 10, minHandH = 82;
    int secHandW = 6, secHandH = 96;

    if (analog) {
      hourHandIdx = imgSpecs.length;
      if (customHourHand != null) {
        hourHandW = customHourHand.width;
        hourHandH = customHourHand.height;
        imgSpecs.add((hourHandW, hourHandH, 8, customHourHand.fmt8Bytes));
      } else {
        imgSpecs.add((
          hourHandW,
          hourHandH,
          8,
          encodeFmt8Hand(
            width: hourHandW,
            height: hourHandH,
            rgb565Color: minRgb,
            bodyWidth: 6,
          ),
        ));
      }

      minHandIdx = imgSpecs.length;
      if (customMinuteHand != null) {
        minHandW = customMinuteHand.width;
        minHandH = customMinuteHand.height;
        imgSpecs.add((minHandW, minHandH, 8, customMinuteHand.fmt8Bytes));
      } else {
        imgSpecs.add((
          minHandW,
          minHandH,
          8,
          encodeFmt8Hand(
            width: minHandW,
            height: minHandH,
            rgb565Color: minRgb,
            bodyWidth: 4,
          ),
        ));
      }

      secHandIdx = imgSpecs.length;
      if (customSecondHand != null) {
        secHandW = customSecondHand.width;
        secHandH = customSecondHand.height;
        imgSpecs.add((secHandW, secHandH, 8, customSecondHand.fmt8Bytes));
      } else {
        imgSpecs.add((
          secHandW,
          secHandH,
          8,
          encodeFmt8Hand(
            width: secHandW,
            height: secHandH,
            rgb565Color: hourRgb,
            bodyWidth: 2,
          ),
        ));
      }
    } else {
      hourImgStart = imgSpecs.length;
      if (customHourDigits != null && customHourDigits.glyphsFmt1.length >= 10) {
        for (var d = 0; d < 10; d++) {
          imgSpecs.add((
            customHourDigits.width,
            customHourDigits.height,
            1,
            customHourDigits.glyphsFmt1[d],
          ));
        }
      } else {
        for (var d = 0; d < 10; d++) {
          imgSpecs.add((
            digitW,
            digitH,
            1,
            _renderGlyphFmt1(
              glyphIndex: d,
              width: digitW,
              height: digitH,
              stroke: stroke,
              fillRgb565: hourRgb,
              outline: digitOutline,
            ),
          ));
        }
      }

      if (separateMinDigits) {
        minImgStart = imgSpecs.length;
        if (customMinuteDigits != null &&
            customMinuteDigits.glyphsFmt1.length >= 10) {
          for (var d = 0; d < 10; d++) {
            imgSpecs.add((
              customMinuteDigits.width,
              customMinuteDigits.height,
              1,
              customMinuteDigits.glyphsFmt1[d],
            ));
          }
        } else {
          for (var d = 0; d < 10; d++) {
            imgSpecs.add((
              digitW,
              digitH,
              1,
              _renderGlyphFmt1(
                glyphIndex: d,
                width: digitW,
                height: digitH,
                stroke: stroke,
                fillRgb565: minRgb,
                outline: digitOutline,
              ),
            ));
          }
        }
      } else {
        minImgStart = hourImgStart;
      }
    }

    // Helper para adicionar conjuntos de dígitos pequenos por cor (10 dígitos + opcional '/')
    int addSmallSet(CustomDigitSpriteSet set, {bool withDateSlash = false}) {
      final start = imgSpecs.length;
      for (var g = 0; g < 10; g++) {
        imgSpecs.add((set.width, set.height, 1, set.glyphsFmt1[g]));
      }
      if (withDateSlash && set.glyphsFmt1.length >= 11) {
        // Slots +10, +11, +12 vazios (0x0 fmt=0) e +13 = '/' (layout oficial do Ultra5!)
        imgSpecs.add((0, 0, 0, Uint8List(0)));
        imgSpecs.add((0, 0, 0, Uint8List(0)));
        imgSpecs.add((0, 0, 0, Uint8List(0)));
        imgSpecs.add((set.width, set.height, 1, set.glyphsFmt1[10]));
      }
      return start;
    }

    // Fonte pequena padrão (fallback) e fontes coloridas dedicadas por complicação
    final needSmallFont = showDate ||
        (!analog && showSeconds) ||
        showBattery ||
        showSteps ||
        showHeartRate ||
        showCalories;
    int smallImgStart = imgSpecs.length;
    final smallW = customSmallDigits?.width ??
        customAccentSmallDigits?.width ??
        12;
    if (needSmallFont) {
      if (customSmallDigits != null &&
          customSmallDigits.glyphsFmt1.length >= 11) {
        smallImgStart = addSmallSet(customSmallDigits, withDateSlash: true);
      } else if (customAccentSmallDigits == null) {
        for (var g = 0; g < 11; g++) {
          imgSpecs.add((
            12,
            18,
            1,
            _renderGlyphFmt1(
              glyphIndex: g,
              width: 12,
              height: 18,
              stroke: 2,
              fillRgb565: minRgb,
              outline: digitOutline,
            ),
          ));
        }
      }
    }

    final int accentSmallStart = (customAccentSmallDigits != null &&
            customAccentSmallDigits.glyphsFmt1.length >= 11)
        ? addSmallSet(customAccentSmallDigits, withDateSlash: true)
        : smallImgStart;
    final int dateSmallStart = (customDateSmallDigits != null &&
            customDateSmallDigits.glyphsFmt1.length >= 11)
        ? addSmallSet(customDateSmallDigits, withDateSlash: true)
        : accentSmallStart;
    final int dateSmallW = customDateSmallDigits?.width ?? smallW;
    final int secondImgStart = (!analog &&
            showSeconds &&
            customSecondDigits != null &&
            customSecondDigits.glyphsFmt1.length >= 10)
        ? addSmallSet(customSecondDigits)
        : accentSmallStart;
    final int batterySmallStart = (customBatterySmallDigits != null &&
            customBatterySmallDigits.glyphsFmt1.length >= 10)
        ? addSmallSet(customBatterySmallDigits)
        : smallImgStart;
    final int hrSmallStart = (customHrSmallDigits != null &&
            customHrSmallDigits.glyphsFmt1.length >= 10)
        ? addSmallSet(customHrSmallDigits)
        : smallImgStart;
    final int calSmallStart = (customCalSmallDigits != null &&
            customCalSmallDigits.glyphsFmt1.length >= 10)
        ? addSmallSet(customCalSmallDigits)
        : smallImgStart;
    final int tempSmallStart = (customTempSmallDigits != null &&
            customTempSmallDigits.glyphsFmt1.length >= 10)
        ? addSmallSet(customTempSmallDigits)
        : (customHrSmallDigits != null &&
                customHrSmallDigits.glyphsFmt1.length >= 10
            ? hrSmallStart
            : smallImgStart);

    // Sprites de dia da semana em português (DOM..SÁB nos dois blocos de 7 = 14 slots)
    int weekdayImgStart = -1;
    if (showDate &&
        customLayout?.weekdayX != null &&
        customLayout?.weekdayY != null &&
        customWeekdaySprites != null &&
        customWeekdaySprites.glyphsFmt1.length >= 7) {
      weekdayImgStart = imgSpecs.length;
      for (var rep = 0; rep < 2; rep++) {
        for (var d = 0; d < 7; d++) {
          imgSpecs.add((
            customWeekdaySprites.width,
            customWeekdaySprites.height,
            1,
            customWeekdaySprites.glyphsFmt1[d],
          ));
        }
      }
    }

    // Animação nativa por sprites (`type=0x04`, `fmt=1`)
    int animImgStart = -1;
    if (customAnimation != null && customAnimation.framesFmt1.isNotEmpty) {
      animImgStart = imgSpecs.length;
      for (final frame in customAnimation.framesFmt1) {
        imgSpecs.add((customAnimation.width, customAnimation.height, 1, frame));
      }
    }

    // Medidor nativo de bateria em 5 níveis (`type=0x03, f=0x06, cnt=5`, `fmt=1`)
    int batGaugeImgStart = -1;
    if (customBatteryGauge != null &&
        customBatteryGauge.levelSpritesFmt1.length >= 5) {
      batGaugeImgStart = imgSpecs.length;
      for (var lv = 0; lv < 5; lv++) {
        imgSpecs.add((
          customBatteryGauge.width,
          customBatteryGauge.height,
          1,
          customBatteryGauge.levelSpritesFmt1[lv],
        ));
      }
    }

    final hasPreview = previewFmt1Bytes != null;
    final previewImgIdx = imgSpecs.length;
    if (hasPreview) {
      imgSpecs.add((previewWidth, previewHeight, 1, previewFmt1Bytes));
    }

    final widgets = <Uint8List>[];

    // w[0]: Background (0x00 para fmt=0/1 sem perda; 0x0C para fmt=3 JPEG)
    final wBg = Uint8List(16);
    wBg[0] = bgWidgetType;
    wBg[13] = 0x01;
    widgets.add(wBg);

    // Animação nativa por sprites (t=0x04, f=0x00, cnt=N, b14=speed)
    if (animImgStart >= 0 && customAnimation != null) {
      final wAnim = Uint8List(16);
      wAnim[0] = 0x04;
      wAnim[1] = animImgStart;
      _setU16le(wAnim, 2, customAnimation.x.clamp(0, 239));
      _setU16le(wAnim, 4, customAnimation.y.clamp(0, 293));
      wAnim[12] = 0x00;
      wAnim[13] = customAnimation.framesFmt1.length.clamp(1, 255);
      wAnim[14] = customAnimation.speed.clamp(1, 255);
      widgets.add(wAnim);
    }

    if (analog) {
      // Ponteiros analógicos centrados em (120, 147)
      final wH = Uint8List(16);
      wH[0] = 0x05; // Hour hand
      wH[1] = hourHandIdx;
      _setU16le(wH, 2, 120 - hourHandW ~/ 2);
      _setU16le(wH, 4, 147 - hourHandH);
      wH[13] = 0x01;
      widgets.add(wH);

      final wM = Uint8List(16);
      wM[0] = 0x06; // Minute hand
      wM[1] = minHandIdx;
      _setU16le(wM, 2, 120 - minHandW ~/ 2);
      _setU16le(wM, 4, 147 - minHandH);
      wM[13] = 0x01;
      widgets.add(wM);

      final wS = Uint8List(16);
      wS[0] = 0x07; // Second hand
      wS[1] = secHandIdx;
      _setU16le(wS, 2, 120 - secHandW ~/ 2);
      _setU16le(wS, 4, 147 - secHandH);
      wS[13] = 0x01;
      widgets.add(wS);
    } else {
      late final int hourX, hourY, minX, minY, secX, secY;
      if (customLayout != null) {
        hourX = customLayout.hourX;
        hourY = customLayout.hourY;
        minX = customLayout.minX;
        minY = customLayout.minY;
        secX = customLayout.secX;
        secY = customLayout.secY;
      } else if (layout == DialClockLayout.inline) {
        hourX = showSeconds ? 20 : 32;
        minX = showSeconds ? 102 : 128;
        switch (position) {
          case DialClockPosition.top:
            hourY = 58;
            minY = 58;
            break;
          case DialClockPosition.center:
            hourY = 104;
            minY = 104;
            break;
          case DialClockPosition.bottom:
            hourY = 144;
            minY = 144;
            break;
        }
        secX = 186;
        secY = hourY + 26;
      } else {
        hourX = (240 - (digitW * 2 + 4)) ~/ 2;
        minX = hourX;
        switch (position) {
          case DialClockPosition.top:
            hourY = 54;
            minY = 54 + digitH + 6;
            break;
          case DialClockPosition.center:
            hourY = 64;
            minY = 64 + digitH + 6;
            break;
          case DialClockPosition.bottom:
            hourY = 82;
            minY = 82 + digitH + 6;
            break;
        }
        secX = minX + digitW * 2 + 8;
        secY = minY + (digitH - 18).clamp(0, 40);
      }

      final wHour = Uint8List(16);
      wHour[0] = 0x01;
      wHour[1] = hourImgStart;
      _setU16le(wHour, 2, hourX.clamp(0, 238));
      _setU16le(wHour, 4, hourY.clamp(0, 290));
      _setU16le(wHour, 6, digitW * 2);
      wHour[10] = 0x00;
      wHour[11] = 0x00; // kerning firme igual ao preview
      wHour[12] = 0x02;
      wHour[13] = 0x0A;
      widgets.add(wHour);

      final wMin = Uint8List(16);
      wMin[0] = 0x01;
      wMin[1] = minImgStart;
      _setU16le(wMin, 2, minX.clamp(0, 238));
      _setU16le(wMin, 4, minY.clamp(0, 290));
      _setU16le(wMin, 6, digitW * 2);
      wMin[10] = 0x00;
      wMin[11] = 0x00;
      wMin[12] = 0x03;
      wMin[13] = 0x0A;
      widgets.add(wMin);

      if (showSeconds) {
        final secW = customSecondDigits?.width ?? smallW;
        final wSec = Uint8List(16);
        wSec[0] = 0x01;
        wSec[1] = secondImgStart;
        _setU16le(wSec, 2, secX.clamp(0, 210));
        _setU16le(wSec, 4, secY.clamp(0, 274));
        _setU16le(wSec, 6, secW * 2 + (customSecondDigits != null ? 2 : 4));
        wSec[12] = 0x04;
        wSec[13] = 0x0A;
        widgets.add(wSec);
      }
    }

    // Medidor nativo de bateria em 5 níveis (t=0x03, f=0x06, cnt=5)
    if (batGaugeImgStart >= 0 && customBatteryGauge != null) {
      final wBatG = Uint8List(16);
      wBatG[0] = 0x03;
      wBatG[1] = batGaugeImgStart;
      _setU16le(wBatG, 2, customBatteryGauge.x.clamp(0, 239));
      _setU16le(wBatG, 4, customBatteryGauge.y.clamp(0, 293));
      wBatG[12] = 0x06; // BATTERY 5-LEVEL
      wBatG[13] = 0x05;
      widgets.add(wBatG);
    }

    // Dia da semana nativo em português (t=0x03 f=0x01 cnt=14)
    if (weekdayImgStart >= 0) {
      final wDay = Uint8List(16);
      wDay[0] = 0x03;
      wDay[1] = weekdayImgStart;
      _setU16le(wDay, 2, customLayout!.weekdayX!);
      _setU16le(wDay, 4, customLayout.weekdayY!);
      wDay[12] = 0x01; // WEEKDAY
      wDay[13] = 0x0E; // 14 slots (7 + 7)
      widgets.add(wDay);
    }

    // Data MM/DD (t=0x01 f=0x07) — usa tabela estendida (+13 = '/')
    if (showDate) {
      final wDate = Uint8List(16);
      wDate[0] = 0x01;
      wDate[1] = dateSmallStart;
      _setU16le(wDate, 2, customLayout?.dateX ?? 26);
      _setU16le(wDate, 4, customLayout?.dateY ?? 24);
      _setU16le(wDate, 6, dateSmallW * 5 + 16);
      wDate[12] = 0x07; // DATE
      wDate[13] = 0x0B;
      widgets.add(wDate);
    }

    // Bateria % (t=0x02 f=0x08) em verde, alinhada à direita antes do '%'
    if (showBattery) {
      final wBat = Uint8List(16);
      wBat[0] = 0x02;
      wBat[1] = batterySmallStart;
      _setU16le(wBat, 2, customLayout?.batteryX ?? 168);
      _setU16le(wBat, 4, customLayout?.batteryY ?? 24);
      _setU16le(wBat, 6, customLayout?.batteryW ?? (smallW * 3 + 8));
      wBat[10] = customLayout?.batteryAlign ?? 0x01;
      wBat[12] = 0x08; // BATTERY
      wBat[13] = 0x0A;
      widgets.add(wBat);
    }

    // Passos (t=0x02 f=0x00) na cor de destaque, centralizado no módulo
    if (showSteps) {
      final wSteps = Uint8List(16);
      wSteps[0] = 0x02;
      wSteps[1] = accentSmallStart;
      _setU16le(wSteps, 2, customLayout?.stepsX ?? 16);
      _setU16le(wSteps, 4, customLayout?.stepsY ?? 236);
      _setU16le(wSteps, 6, customLayout?.stepsW ?? 65);
      wSteps[10] = customLayout?.stepsAlign ?? 0x02;
      wSteps[12] = 0x00; // STEPS
      wSteps[13] = 0x0B;
      widgets.add(wSteps);
    }

    // Batimentos BPM (t=0x02 f=0x03) em carmim, centralizado no módulo
    if (showHeartRate) {
      final wHr = Uint8List(16);
      wHr[0] = 0x02;
      wHr[1] = hrSmallStart;
      _setU16le(wHr, 2, customLayout?.hrX ?? 87);
      _setU16le(wHr, 4, customLayout?.hrY ?? 236);
      _setU16le(wHr, 6, customLayout?.hrW ?? 65);
      wHr[10] = customLayout?.hrAlign ?? 0x02;
      wHr[12] = 0x03; // HEART RATE
      wHr[13] = 0x0B;
      widgets.add(wHr);
    }

    // Calorias Kcal (t=0x02 f=0x01) em âmbar/amarelo, centralizado no módulo
    if (showCalories) {
      final wCal = Uint8List(16);
      wCal[0] = 0x02;
      wCal[1] = calSmallStart;
      _setU16le(wCal, 2, customLayout?.calX ?? 158);
      _setU16le(wCal, 4, customLayout?.calY ?? 236);
      _setU16le(wCal, 6, customLayout?.calW ?? 65);
      wCal[10] = customLayout?.calAlign ?? 0x02;
      wCal[12] = 0x01; // CALORIES
      wCal[13] = 0x0B;
      widgets.add(wCal);
    }

    // Temperatura ambiente ao vivo (t=0x02 f=0x0A, validado em hardware Ultra5 = °C)
    if (customLayout?.tempX != null && customLayout?.tempY != null) {
      final wTemp = Uint8List(16);
      wTemp[0] = 0x02;
      wTemp[1] = tempSmallStart;
      _setU16le(wTemp, 2, customLayout!.tempX!);
      _setU16le(wTemp, 4, customLayout.tempY!);
      _setU16le(wTemp, 6, customLayout.tempW);
      wTemp[10] = customLayout.tempAlign;
      wTemp[12] = 0x0A; // TEMPERATURE (°C)
      wTemp[13] = 0x0B;
      widgets.add(wTemp);
    }

    // Áreas interativas de toque nativas (t=0x0A, idx=0xFF, b13=0x01, b15=action)
    if (touchHotspots != null) {
      for (final h in touchHotspots) {
        final wTap = Uint8List(16);
        wTap[0] = 0x0A;
        wTap[1] = 0xFF;
        _setU16le(wTap, 2, h.x.clamp(0, 239));
        _setU16le(wTap, 4, h.y.clamp(0, 293));
        _setU16le(wTap, 6, h.width.clamp(1, 240));
        _setU16le(wTap, 8, h.height.clamp(1, 294));
        wTap[13] = 0x01;
        wTap[15] = h.action & 0xFF;
        widgets.add(wTap);
      }
    }

    // Miniatura Preview (t=0x08)
    if (hasPreview) {
      final wPrev = Uint8List(16);
      wPrev[0] = 0x08;
      wPrev[1] = previewImgIdx;
      wPrev[13] = 0x01;
      widgets.add(wPrev);
    }

    final widgetSize = widgets.length * 16;
    final imgTableSize = imgSpecs.length * 12;
    final dataBase = widgetTableOffset + widgetSize + imgTableSize;

    final relOffsets = <int>[];
    var cursor = 0;
    for (final spec in imgSpecs) {
      relOffsets.add(cursor);
      cursor += spec.$4.length;
    }

    final totalNoFooter = dataBase + cursor;
    final totalWithFooter = totalNoFooter + 4;
    final out = Uint8List(totalWithFooter);
    out.fillRange(0, widgetTableOffset, 0xFF);

    final magicBytes = ascii.encode('BCSDIAL$versionStamp');
    out.setRange(0, magicBytes.length, magicBytes);
    if (bgWidgetType == 0x0C) {
      // Cabeçalho de mostrador JPEG (fmt=3), igual a `176007729796471.bin`
      out[magicBytes.length] = 0x00;
      out[magicBytes.length + 1] = 0x01;
    }

    out[0x20] = 0x5E;
    out[0x21] = 0x2C;
    _setU32le(out, 0x22, widgetSize);
    _setU32le(out, 0x26, imgTableSize);
    _setU32le(out, 0x40, totalNoFooter);

    var wOff = widgetTableOffset;
    for (final w in widgets) {
      out.setRange(wOff, wOff + 16, w);
      wOff += 16;
    }

    var iOff = widgetTableOffset + widgetSize;
    for (var i = 0; i < imgSpecs.length; i++) {
      final spec = imgSpecs[i];
      _setU16le(out, iOff + 0, spec.$1);
      _setU16le(out, iOff + 2, spec.$2);
      _setU32le(out, iOff + 4, spec.$1 == 0 ? 0 : relOffsets[i]);
      _setU32le(out, iOff + 8, spec.$3);
      iOff += 12;
    }

    var dOff = dataBase;
    for (final spec in imgSpecs) {
      out.setRange(dOff, dOff + spec.$4.length, spec.$4);
      dOff += spec.$4.length;
    }

    out[totalNoFooter] = 0x42;
    out[totalNoFooter + 1] = 0x43;
    out[totalNoFooter + 2] = 0x42;
    out[totalNoFooter + 3] = 0x43;

    return out;
  }

  static Uint8List buildMinimalStaticDial({
    required Uint8List backgroundJpeg240x294,
    String versionStamp = '20261219120000',
  }) =>
      buildPhotoClockDial(
        backgroundJpeg240x294: backgroundJpeg240x294,
        versionStamp: versionStamp,
      );

  /// Gera um mostrador diagnóstico `240x294` em grade 2×6 com 12 campos `t=0x02`
  /// desconhecidos (`0x02, 0x04..0x07, 0x09..0x0F`) para descobrir no hardware
  /// Ultra5 qual código exibe temperatura / clima nativamente.
  static Uint8List buildFieldProbeDial({
    required Uint8List backgroundFmt1Bytes,
    required CustomDigitSpriteSet digitSprites,
    Uint8List? previewFmt1Bytes,
    int previewWidth = 160,
    int previewHeight = 189,
    List<int> fields = const [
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
    ],
    String versionStamp = '20261221131500',
  }) {
    final imgSpecs = <(int w, int h, int fmt, Uint8List data)>[
      (240, 294, 1, backgroundFmt1Bytes),
    ];
    final digitStart = imgSpecs.length;
    for (var d = 0; d < 10; d++) {
      imgSpecs.add((digitSprites.width, digitSprites.height, 1, digitSprites.glyphsFmt1[d]));
    }
    // Slots +10..+12 vazios para compatibilidade com cnt=11
    imgSpecs.add((0, 0, 0, Uint8List(0)));

    final hasPreview = previewFmt1Bytes != null;
    final previewImgIdx = imgSpecs.length;
    if (hasPreview) {
      imgSpecs.add((previewWidth, previewHeight, 1, previewFmt1Bytes));
    }

    final widgets = <Uint8List>[];
    final wBg = Uint8List(16);
    wBg[0] = 0x00;
    wBg[13] = 0x01;
    widgets.add(wBg);

    for (var i = 0; i < fields.length && i < 12; i++) {
      final col = i % 2;
      final row = i ~/ 2;
      final x = 44 + col * 116;
      final y = 38 + row * 42;
      final w = Uint8List(16);
      w[0] = 0x02;
      w[1] = digitStart;
      _setU16le(w, 2, x);
      _setU16le(w, 4, y);
      _setU16le(w, 6, 72);
      w[10] = 0x00; // esquerda
      w[12] = fields[i] & 0xFF;
      w[13] = 0x0B;
      widgets.add(w);
    }

    if (hasPreview) {
      final wPrev = Uint8List(16);
      wPrev[0] = 0x08;
      wPrev[1] = previewImgIdx;
      wPrev[13] = 0x01;
      widgets.add(wPrev);
    }

    final widgetSize = widgets.length * 16;
    final imgTableSize = imgSpecs.length * 12;
    final dataBase = widgetTableOffset + widgetSize + imgTableSize;

    final relOffsets = <int>[];
    var cursor = 0;
    for (final spec in imgSpecs) {
      relOffsets.add(cursor);
      cursor += spec.$4.length;
    }

    final totalNoFooter = dataBase + cursor;
    final out = Uint8List(totalNoFooter + 4);
    out.fillRange(0, widgetTableOffset, 0xFF);

    final magicBytes = ascii.encode('BCSDIAL$versionStamp');
    out.setRange(0, magicBytes.length, magicBytes);
    out[0x20] = 0x5E;
    out[0x21] = 0x2C;
    _setU32le(out, 0x22, widgetSize);
    _setU32le(out, 0x26, imgTableSize);
    _setU32le(out, 0x40, totalNoFooter);

    var wOff = widgetTableOffset;
    for (final w in widgets) {
      out.setRange(wOff, wOff + 16, w);
      wOff += 16;
    }
    var iOff = widgetTableOffset + widgetSize;
    for (var i = 0; i < imgSpecs.length; i++) {
      final spec = imgSpecs[i];
      _setU16le(out, iOff + 0, spec.$1);
      _setU16le(out, iOff + 2, spec.$2);
      _setU32le(out, iOff + 4, spec.$1 == 0 ? 0 : relOffsets[i]);
      _setU32le(out, iOff + 8, spec.$3);
      iOff += 12;
    }
    var dOff = dataBase;
    for (final spec in imgSpecs) {
      out.setRange(dOff, dOff + spec.$4.length, spec.$4);
      dOff += spec.$4.length;
    }
    out[totalNoFooter] = 0x42;
    out[totalNoFooter + 1] = 0x43;
    out[totalNoFooter + 2] = 0x42;
    out[totalNoFooter + 3] = 0x43;
    return out;
  }
}
