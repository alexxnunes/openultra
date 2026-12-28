import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_ultra/protocol/bc_frame.dart';
import 'package:open_ultra/protocol/bc_parser.dart';
import 'package:open_ultra/protocol/bcsdial.dart';
import 'package:open_ultra/protocol/watch_models.dart';

void main() {
  group('BcFrame & BcParser (frames reais do Ultra5)', () {
    test('parse firmware version (0x3E)', () {
      final raw = BcFrame.hexToBytes('BC3E030C4E4A2D4641502D322E302E34BB');
      final frame = BcFrame.tryParse(raw);
      expect(frame, isNotNull);
      expect(BcParser.parseFirmwareVersion(frame!), 'NJ-FAP-2.0.4');
    });

    test('parse device model (0x3C)', () {
      final raw = BcFrame.hexToBytes('BC3C0303464150D7');
      final frame = BcFrame.tryParse(raw);
      expect(frame, isNotNull);
      expect(BcParser.parseDeviceModel(frame!), 'FAP');
    });

    test('parse battery (0x48)', () {
      final raw = BcFrame.hexToBytes('BC4803052A240E00005C');
      final frame = BcFrame.tryParse(raw);
      expect(frame, isNotNull);
      final b = BcParser.parseBattery(frame!);
      expect(b, isNotNull);
      expect(b!.levelPercent, 42);
      expect(b.isCharging, isFalse);
    });

    test('parse device capabilities (0x79)', () {
      final raw = BcFrame.hexToBytes(
        'BC7903382601F000BD00A000000000000000010101010101010707070101040001010001010100012E00000001010001030101010101000000000000D5',
      );
      final frame = BcFrame.tryParse(raw);
      expect(frame, isNotNull);
      final c = BcParser.parseCapabilities(frame!);
      expect(c, isNotNull);
      expect(c!.lcdWidth, 240);
      expect(c.lcdHeight, 294);
      expect(c.previewWidth, 160);
      expect(c.previewHeight, 189);
    });

    test('parse daily activity totals (0x69)', () {
      final raw = BcFrame.hexToBytes(
        'BC6903144C020000CE000000B80A00005600000000006D01A2',
      );
      final frame = BcFrame.tryParse(raw);
      expect(frame, isNotNull);
      final act = BcParser.parseDailyTotals(frame!);
      expect(act, isNotNull);
      expect(act!.steps, 588);
      expect(act.caloriesKcal, closeTo(20.6, 0.01));
      expect(act.distanceKm, closeTo(0.2744, 0.0001));
      expect(act.heartRateBpm, 86);
    });

    test('parse sleep record (0x4F)', () {
      final raw = BcFrame.hexToBytes(
        'BC4F033E9200000012010000B400000036B0256B9E1A266B000E012A0204021B0121011002230109012B02110218012401140228013A0202021F0111000C003C003C89',
      );
      final frame = BcFrame.tryParse(raw);
      expect(frame, isNotNull);
      final sleep = BcParser.parseSleepRecord(frame!);
      expect(sleep, isNotNull);
      expect(sleep!.lightMinutes, 274);
      expect(sleep.deepMinutes, 180);
      expect(sleep.totalMinutes, 454);
      expect(sleep.segments, isNotEmpty);
    });

    test('build step goal (0x49) matches captured frame', () {
      final frame = BcParser.buildStepGoal(10000);
      expect(frame.toHex(), 'BC4902041027000037');
    });

    test('build current weather (0x53) matches captured frame', () {
      final frame = BcParser.buildCurrentWeather(
        conditionCode: 2,
        temperatureCelsius: 25,
      );
      expect(frame.toHex(), 'BC53020202191B');
    });

    test('rejects frame with invalid checksum', () {
      final bad = BcFrame.hexToBytes('BC3C0303464150FF');
      expect(BcFrame.tryParse(bad), isNull);
    });

    test('build findWatch (0x00) matches captured frames', () {
      expect(BcParser.buildFindWatch(start: true).toHex(), 'BC0002010000');
      expect(BcParser.buildFindWatch(start: false).toHex(), 'BC0002010101');
    });

    test('build 7-day weather forecast (0x52) produces valid 117B frame', () {
      final days = List.generate(
        7,
        (i) => WeatherForecastDay(
          dayOfWeek: i,
          conditionCode: 2,
          tempMaxC: 29,
          tempMinC: 20,
          pressureHpa: 953,
          uvIndex: 10,
          humidityPercent: 70,
        ),
      );
      final frame = BcParser.buildWeatherForecast7Days(days);
      final bytes = frame.toBytes();
      expect(bytes.length, 117);
      expect(BcFrame.tryParse(bytes), isNotNull);
    });

    test('parse flash erase (0x72), dial start ack (0xC8), and done (0xCA)', () {
      final erase = BcFrame.tryParse(BcFrame.hexToBytes('BC7203021C001C'))!;
      expect(BcParser.parseFlashEraseRemaining(erase), 28);

      final ackFrame = BcFrame.tryParse(
        BcFrame.hexToBytes('BCC803070144CC06009107AF'),
      )!;
      final ack = BcParser.parseDialPushStartAck(ackFrame)!;
      expect(ack.dialType, 1);
      expect(ack.fileSize, 445508);
      expect(ack.totalPackets, 1937);

      final startReq = BcParser.buildDialPushStart(fileSize: 445508);
      expect(startReq.toHex(), 'BCC802070144CC06009107AF');

      final done = BcFrame.tryParse(BcFrame.hexToBytes('BCCA030300000000'))!;
      expect(BcParser.parseDialPushDoneSuccess(done), isTrue);
    });

    test('BcsDialFile builds, parses, and extracts embedded JPEG + 10 fmt=1 digits', () {
      final minimalJpeg = Uint8List.fromList([
        0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0xFF, 0xD9,
      ]);
      final bin = BcsDialFile.buildPhotoClockDial(
        backgroundJpeg240x294: minimalJpeg,
        clockArgbColor: 0xFF22D3EE,
        position: DialClockPosition.center,
        showDate: false,
      );
      final parsed = BcsDialFile.tryParse(bin);
      expect(parsed, isNotNull);
      expect(parsed!.images.length, 11); // 1 bg + 10 digits 0..9
      expect(parsed.images.first.width, 240);
      expect(parsed.images.first.height, 294);
      expect(parsed.images[1].width, 42);
      expect(parsed.images[1].height, 62);
      expect(parsed.images[1].format, 1);
      expect(parsed.extractJpeg(0), minimalJpeg);
      expect(parsed.flashBlocksRequired, greaterThanOrEqualTo(1));
    });

    test('Apple-inspired preset generates valid BCSDIAL with date + rounded preview', () {
      final bg = BcsDialFile.generatePresetBackgroundJpeg(
        preset: DialPresetStyle.modularUltra,
        accentArgb: 0xFFFF6B00,
      );
      final prev = BcsDialFile.buildRoundedPreviewFromJpeg(bg);
      final bin = BcsDialFile.buildPhotoClockDial(
        backgroundJpeg240x294: bg,
        previewFmt1Bytes: prev,
        clockArgbColor: 0xFFFF6B00,
        minuteArgbColor: 0xFFFFFFFF,
        showDate: true,
      );
      final parsed = BcsDialFile.tryParse(bin);
      expect(parsed, isNotNull);
      // 1 bg + 10 hour digits + 10 min digits + 11 date sprites + 1 preview = 33
      expect(parsed!.images.length, 33);
      expect(parsed.images.last.width, 160);
      expect(parsed.images.last.height, 189);
      expect(parsed.images.last.format, 1);
    });

    test('dial apply (0xCA) and alarms (0x5A) match real captures byte-for-byte', () {
      expect(BcParser.buildDialPushApply().toHex(), 'BCCA02010505');
      expect(BcParser.buildReadAlarms().toHex(), 'BC5A0101FFFF');

      final writeFrame = BcParser.buildWriteAlarms(const [
        WatchAlarm(slot: 0, enabled: true, repeatMask: 0x03, flags: 0x10, hour: 7, minute: 20),
      ]);
      expect(
        writeFrame.toHex(),
        'BC5A0215FF01031007140000000000000000000000000000002E',
      );

      final parsed = BcParser.parseAlarms(
        BcFrame.tryParse(
          BcFrame.hexToBytes('BC5A0315FF01031007140000000000000000000000000000002E'),
        )!,
      )!;
      expect(parsed.length, 4);
      expect(parsed[0].enabled, isTrue);
      expect(parsed[0].formattedTime, '07:20');
      expect(parsed[1].enabled, isFalse);
    });

    test('Analog Wayfinder BCSDIAL builds valid fmt=8 hands and RGBA encoders work', () {
      final rgba = Uint8List(4 * 4 * 4);
      for (var i = 0; i < 16; i++) {
        rgba[i * 4] = 0xFF;
        rgba[i * 4 + 1] = 0x6B;
        rgba[i * 4 + 2] = 0x00;
        rgba[i * 4 + 3] = i.isEven ? 0xFF : 0x00;
      }
      final fmt1 = BcsDialFile.encodeFmt1FromRgba(
        width: 4,
        height: 4,
        rgbaBytes: rgba,
      );
      expect(fmt1.length, greaterThan(12));

      final fmt8 = BcsDialFile.encodeFmt8FromRgba(
        width: 4,
        height: 4,
        rgbaBytes: rgba,
      );
      expect(fmt8.length, 4 * 4 * 3);
      expect(fmt8[0], 0xFF);
      expect(fmt8[3], 0x00);

      final bg = BcsDialFile.generatePresetBackgroundJpeg(
        preset: DialPresetStyle.wayfinder,
        accentArgb: 0xFFFF6B00,
      );
      final bin = BcsDialFile.buildPhotoClockDial(
        backgroundJpeg240x294: bg,
        analog: true,
        showDate: true,
        showBattery: true,
        showSteps: true,
        showHeartRate: true,
      );
      final parsed = BcsDialFile.tryParse(bin);
      expect(parsed, isNotNull);
      // 1 bg + 3 hands (fmt=8) + 11 small glyphs = 15
      expect(parsed!.images.length, 15);
      expect(parsed.images[1].format, 8);
      expect(parsed.images[2].format, 8);
      expect(parsed.images[3].format, 8);
    });

    test('User profile (0x41), preferences (0x42-0x46), BP (0x6B) and notif mask (0x7D) match real captures', () {
      final profileFrame = BcParser.buildUserProfile(
        const UserPhysicalProfile(
          isMale: true,
          heightCm: 170,
          weightKg: 70,
          birthYear: 1990,
          birthMonth: 5,
          birthDay: 15,
        ),
        now: DateTime(2026, 11, 11),
      );
      expect(profileFrame.toHex(), 'BC41020901AA46240F05C60700F6');

      expect(BcParser.buildDistanceUnit(metricKm: true).toHex(), 'BC4202010000');
      expect(BcParser.buildTimeFormat(is24Hour: true).toHex(), 'BC4402010000');
      expect(BcParser.buildTempUnit(celsius: true).toHex(), 'BC4502010000');
      expect(BcParser.buildLanguage(0x03).toHex(), 'BC4602010303');
      expect(BcParser.buildNotificationMask(0x01DE).toHex(), 'BC7D0204DE010000DF');

      final bpPayload = Uint8List(96);
      bpPayload[10] = 122;
      bpPayload[11] = 81;
      final bpFrame = BcFrame.build(
        cmd: BcOpcode.bloodPressureSeries,
        direction: BcDirection.notify,
        payload: bpPayload,
      );
      final bpList = BcParser.parseBloodPressureSeries(bpFrame)!;
      expect(bpList.length, 48);
      expect(bpList[5].systolic, 122);
      expect(bpList[5].diastolic, 81);
      expect(bpList[5].isValid, isTrue);
      expect(bpList[0].isValid, isFalse);
    });

    test('Lossless fmt=1 and fmt=0 backgrounds use widget type 0x00 with zero JPEG dependency', () {
      final rgba = Uint8List(240 * 294 * 4);
      final fmt1Bg = BcsDialFile.encodeFmt1FromRgba(
        width: 240,
        height: 294,
        rgbaBytes: rgba,
        alphaThreshold: 0,
      );
      final bin = BcsDialFile.buildPhotoClockDial(
        backgroundFmt1Bytes: fmt1Bg,
        showDate: true,
        showSteps: true,
        showHeartRate: true,
        showCalories: true,
      );
      final parsed = BcsDialFile.tryParse(bin);
      expect(parsed, isNotNull);
      expect(parsed!.images[0].format, 1);
      expect(bin[0x100], 0x00); // w[0] background type 0x00

      final fmt0Bg = BcsDialFile.encodeFmt0FromRgba(
        width: 240,
        height: 294,
        rgbaBytes: rgba,
      );
      expect(fmt0Bg.length, 240 * 294 * 2);
      final bin0 = BcsDialFile.buildPhotoClockDial(backgroundFmt0Bytes: fmt0Bg);
      final parsed0 = BcsDialFile.tryParse(bin0);
      expect(parsed0!.images[0].format, 0);
      expect(bin0[0x100], 0x00);
      expect(bin0[21], 0xFF); // static fmt=0/1 header keeps 0xFF at 0x15..0x16

      // JPEG preset must be YUV 4:2:0 (comps 0x22, 0x11, 0x11) for JieLi hardware decoder
      final jpg = BcsDialFile.generatePresetBackgroundJpeg(
        preset: DialPresetStyle.modularUltra,
        accentArgb: 0xFFFF6B00,
      );
      var sofIdx = -1;
      for (var i = 0; i < jpg.length - 18; i++) {
        if (jpg[i] == 0xFF && jpg[i + 1] == 0xC0) {
          sofIdx = i;
          break;
        }
      }
      expect(sofIdx, greaterThan(0));
      expect(jpg[sofIdx + 11], 0x22);
      expect(jpg[sofIdx + 14], 0x11);
      expect(jpg[sofIdx + 17], 0x11);
    });

    test('fmt=1 hardware alpha (op=2) emits 1..99 transparency runs and Bayer dither preserves pure black/white', () {
      // 8x1 row: [transparent, 25% alpha orange, 50% alpha orange, 75% alpha orange, 4x opaque orange]
      final row = Uint8List(8 * 4);
      final alphas = [0, 64, 128, 192, 255, 255, 255, 255];
      for (var x = 0; x < 8; x++) {
        row[x * 4 + 0] = 0xFF;
        row[x * 4 + 1] = 0x6B;
        row[x * 4 + 2] = 0x00;
        row[x * 4 + 3] = alphas[x];
      }
      final fmt1 = BcsDialFile.encodeFmt1FromRgba(
        width: 8,
        height: 1,
        rgbaBytes: row,
        useHardwareAlpha: true,
      );
      // 3-byte row end header + op3 (2B) + op2 (4+3=7B) + op1 (4B) = 16 bytes
      expect(fmt1.length, 16);
      final body = fmt1.sublist(3);
      expect(body[0], 0x03); // transparent
      expect(body[1], 1);
      expect(body[2], 0x02); // hardware anti-alias run
      expect(body[3], 3); // 3 semi-transparent pixels grouped together
      // Transparency bytes must all be in 1..99 and strictly decreasing (more opaque -> lower t)
      final t0 = body[6];
      final t1 = body[7];
      final t2 = body[8];
      expect(t0, inInclusiveRange(1, 99));
      expect(t1, inInclusiveRange(1, 99));
      expect(t2, inInclusiveRange(1, 99));
      expect(t0, greaterThan(t1));
      expect(t1, greaterThan(t2));
      expect(body[9], 0x01); // solid run of 4 opaque orange pixels
      expect(body[10], 4);

      // Pure OLED black & pure white must remain untouched under Bayer 4x4 dithering
      final bw = Uint8List(4 * 4);
      bw[0] = 0; bw[1] = 0; bw[2] = 0; bw[3] = 255;
      bw[4] = 255; bw[5] = 255; bw[6] = 255; bw[7] = 255;
      final ditheredFmt0 = BcsDialFile.encodeFmt0FromRgba(
        width: 2,
        height: 2,
        rgbaBytes: bw,
        dither: true,
      );
      expect(ditheredFmt0[0], 0x00);
      expect(ditheredFmt0[1], 0x00);
      expect(ditheredFmt0[2], 0xFF);
      expect(ditheredFmt0[3], 0xFF);
    });

    test('Native t=0x04 sprite animation emits valid widget and fmt=1 frames', () {
      final bgRgba = Uint8List(240 * 294 * 4);
      final bgFmt1 = BcsDialFile.encodeFmt1FromRgba(
        width: 240,
        height: 294,
        rgbaBytes: bgRgba,
        alphaThreshold: 0,
      );
      final frameRgba = Uint8List(16 * 16 * 4);
      for (var i = 0; i < 16 * 16; i++) {
        frameRgba[i * 4] = 0xA3;
        frameRgba[i * 4 + 1] = 0xE6;
        frameRgba[i * 4 + 2] = 0x35;
        frameRgba[i * 4 + 3] = 255;
      }
      final frameFmt1 = BcsDialFile.encodeFmt1FromRgba(
        width: 16,
        height: 16,
        rgbaBytes: frameRgba,
        useHardwareAlpha: true,
      );

      final bin = BcsDialFile.buildPhotoClockDial(
        backgroundFmt1Bytes: bgFmt1,
        customAnimation: CustomAnimationSpriteSet(
          x: 10,
          y: 68,
          width: 16,
          height: 16,
          speed: 0x06,
          framesFmt1: List.filled(8, frameFmt1),
        ),
      );
      final parsed = BcsDialFile.tryParse(bin);
      expect(parsed, isNotNull);

      // w[1] must be the animation widget (t=0x04, x=10, y=68, cnt=8, speed=6)
      final wAnimOff = BcsDialFile.widgetTableOffset + 16;
      expect(bin[wAnimOff], 0x04);
      final animIdx = bin[wAnimOff + 1];
      expect(bin[wAnimOff + 2] | (bin[wAnimOff + 3] << 8), 10);
      expect(bin[wAnimOff + 4] | (bin[wAnimOff + 5] << 8), 68);
      expect(bin[wAnimOff + 12], 0x00);
      expect(bin[wAnimOff + 13], 8);
      expect(bin[wAnimOff + 14], 0x06);

      for (var k = 0; k < 8; k++) {
        final entry = parsed!.images[animIdx + k];
        expect(entry.width, 16);
        expect(entry.height, 16);
        expect(entry.format, 1);
      }
    });

    test('Native t=0x03 f=0x06 5-level battery gauge emits valid widget and sprites', () {
      final bgRgba = Uint8List(240 * 294 * 4);
      final bgFmt1 = BcsDialFile.encodeFmt1FromRgba(
        width: 240,
        height: 294,
        rgbaBytes: bgRgba,
        alphaThreshold: 0,
      );
      final lvRgba = Uint8List(12 * 12 * 4);
      for (var i = 0; i < 12 * 12; i++) {
        lvRgba[i * 4 + 1] = 0xD4;
        lvRgba[i * 4 + 2] = 0xBF;
        lvRgba[i * 4 + 3] = 255;
      }
      final lvFmt1 = BcsDialFile.encodeFmt1FromRgba(
        width: 12,
        height: 12,
        rgbaBytes: lvRgba,
        useHardwareAlpha: true,
      );

      final bin = BcsDialFile.buildPhotoClockDial(
        backgroundFmt1Bytes: bgFmt1,
        customBatteryGauge: CustomBatteryGaugeSet(
          x: 34,
          y: 140,
          width: 12,
          height: 12,
          levelSpritesFmt1: List.filled(5, lvFmt1),
        ),
      );
      final parsed = BcsDialFile.tryParse(bin);
      expect(parsed, isNotNull);

      var found = false;
      final wCount = parsed!.widgetTableSize ~/ 16;
      for (var i = 0; i < wCount; i++) {
        final off = BcsDialFile.widgetTableOffset + i * 16;
        if (bin[off] == 0x03 && bin[off + 12] == 0x06) {
          found = true;
          final idx = bin[off + 1];
          expect(bin[off + 2] | (bin[off + 3] << 8), 34);
          expect(bin[off + 4] | (bin[off + 5] << 8), 140);
          expect(bin[off + 13], 5);
          for (var lv = 0; lv < 5; lv++) {
            expect(parsed.images[idx + lv].width, 12);
            expect(parsed.images[idx + lv].height, 12);
            expect(parsed.images[idx + lv].format, 1);
          }
        }
      }
      expect(found, isTrue);
    });

    test('Native t=0x0A touch hotspots emit exact 16B entries for BPM and Activity', () {
      final bgRgba = Uint8List(240 * 294 * 4);
      final bgFmt1 = BcsDialFile.encodeFmt1FromRgba(
        width: 240,
        height: 294,
        rgbaBytes: bgRgba,
        alphaThreshold: 0,
      );
      final bin = BcsDialFile.buildPhotoClockDial(
        backgroundFmt1Bytes: bgFmt1,
        touchHotspots: const [
          DialTouchHotspot(
            x: 28,
            y: 208,
            width: 56,
            height: 56,
            action: DialTouchHotspot.actionHeartRate,
          ),
          DialTouchHotspot(
            x: 92,
            y: 132,
            width: 124,
            height: 64,
            action: DialTouchHotspot.actionActivity,
          ),
        ],
      );
      final parsed = BcsDialFile.tryParse(bin);
      expect(parsed, isNotNull);

      final foundActions = <int>[];
      final wCount = parsed!.widgetTableSize ~/ 16;
      for (var i = 0; i < wCount; i++) {
        final off = BcsDialFile.widgetTableOffset + i * 16;
        if (bin[off] == 0x0A) {
          expect(bin[off + 1], 0xFF);
          expect(bin[off + 13], 0x01);
          foundActions.add(bin[off + 15]);
        }
      }
      expect(foundActions, [
        DialTouchHotspot.actionHeartRate,
        DialTouchHotspot.actionActivity,
      ]);
    });

    test('buildFieldProbeDial emits 12 t=0x02 probe widgets in valid BCSDIAL', () {
      final dummyBg = BcsDialFile.encodeFmt1FromRgba(
        width: 240,
        height: 294,
        rgbaBytes: Uint8List(240 * 294 * 4),
        alphaThreshold: 0,
      );
      final dummyGlyph = BcsDialFile.encodeFmt1FromRgba(
        width: 10,
        height: 16,
        rgbaBytes: Uint8List(10 * 16 * 4),
        alphaThreshold: 0,
      );
      final digits = CustomDigitSpriteSet(
        width: 10,
        height: 16,
        glyphsFmt1: List.filled(10, dummyGlyph),
      );
      final bin = BcsDialFile.buildFieldProbeDial(
        backgroundFmt1Bytes: dummyBg,
        digitSprites: digits,
      );
      final parsed = BcsDialFile.tryParse(bin);
      expect(parsed, isNotNull);
      final wCount = parsed!.widgetTableSize ~/ 16;
      var probeCount = 0;
      for (var i = 0; i < wCount; i++) {
        final off = BcsDialFile.widgetTableOffset + i * 16;
        if (bin[off] == 0x02) probeCount++;
      }
      expect(probeCount, 12);
    });

    test('tempX/tempY emits native temperature widget t=0x02 f=0x0A', () {
      final dummyBg = BcsDialFile.encodeFmt1FromRgba(
        width: 240,
        height: 294,
        rgbaBytes: Uint8List(240 * 294 * 4),
        alphaThreshold: 0,
      );
      final bin = BcsDialFile.buildPhotoClockDial(
        backgroundFmt1Bytes: dummyBg,
        customLayout: const DialWidgetLayoutSpec(
          hourX: 36,
          hourY: 62,
          minX: 128,
          minY: 62,
          tempX: 100,
          tempY: 226,
          tempW: 40,
          tempAlign: 1,
        ),
      );
      final parsed = BcsDialFile.tryParse(bin);
      expect(parsed, isNotNull);
      var foundTemp = false;
      final wCount = parsed!.widgetTableSize ~/ 16;
      for (var i = 0; i < wCount; i++) {
        final off = BcsDialFile.widgetTableOffset + i * 16;
        if (bin[off] == 0x02 && bin[off + 12] == 0x0A) {
          foundTemp = true;
          expect(bin[off + 10], 1); // center align on Ultra5
        }
      }
      expect(foundTemp, isTrue);
    });
  });
}
