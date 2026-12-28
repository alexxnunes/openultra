import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class IncomingPhoneNotification {
  final String packageName;
  final String title;
  final String text;
  final String category;
  final DateTime timestamp;

  const IncomingPhoneNotification({
    required this.packageName,
    required this.title,
    required this.text,
    required this.category,
    required this.timestamp,
  });
}

class DeviceLocationCoords {
  final double latitude;
  final double longitude;
  final String cityName;

  const DeviceLocationCoords({
    required this.latitude,
    required this.longitude,
    this.cityName = '',
  });
}

/// Ponte nativa com o Android (Foreground Service, GPS e NotificationListenerService).
/// Totalmente segura na Web (retorna no-ops quando `!isAndroid`).
abstract final class AndroidNativeBridge {
  static const _method = MethodChannel('dev.openultra/native');
  static const _notifEvents = EventChannel('dev.openultra/notifications');

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static Stream<IncomingPhoneNotification> get notificationStream {
    if (!isAndroid) return const Stream.empty();
    return _notifEvents.receiveBroadcastStream().map((raw) {
      final map = Map<Object?, Object?>.from(raw as Map);
      return IncomingPhoneNotification(
        packageName: (map['package'] as String?) ?? '',
        title: (map['title'] as String?) ?? '',
        text: (map['text'] as String?) ?? '',
        category: (map['category'] as String?) ?? '',
        timestamp: DateTime.fromMillisecondsSinceEpoch(
          (map['timestamp'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
  }

  static Future<void> startKeepAlive({
    required String title,
    required String text,
  }) async {
    if (!isAndroid) return;
    try {
      await _method.invokeMethod<void>('startKeepAlive', {
        'title': title,
        'text': text,
      });
    } catch (_) {}
  }

  static Future<void> stopKeepAlive() async {
    if (!isAndroid) return;
    try {
      await _method.invokeMethod<void>('stopKeepAlive');
    } catch (_) {}
  }

  static Future<bool> isNotificationAccessGranted() async {
    if (!isAndroid) return false;
    try {
      return await _method.invokeMethod<bool>('isNotificationAccessGranted') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openNotificationAccessSettings() async {
    if (!isAndroid) return;
    try {
      await _method.invokeMethod<void>('openNotificationAccessSettings');
    } catch (_) {}
  }

  static Future<DeviceLocationCoords?> getCurrentLocation() async {
    if (!isAndroid) return null;
    try {
      final raw = await _method.invokeMethod<Map<Object?, Object?>>(
        'getCurrentLocation',
      );
      if (raw == null) return null;
      final lat = (raw['lat'] as num?)?.toDouble();
      final lon = (raw['lon'] as num?)?.toDouble();
      if (lat == null || lon == null) return null;
      return DeviceLocationCoords(
        latitude: lat,
        longitude: lon,
        cityName: (raw['city'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}
