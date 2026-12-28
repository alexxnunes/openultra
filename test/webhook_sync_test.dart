import 'package:flutter_test/flutter_test.dart';
import 'package:open_ultra/integrations/webhook_sync.dart';
import 'package:open_ultra/protocol/watch_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WebhookSyncService', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('validates HTTPS for public hosts and permits HTTP only on private/local/Tailscale hosts', () {
      expect(
        WebhookSyncService.validateEndpointUrl('https://api.example.com/health/sync'),
        isNull,
      );
      expect(
        WebhookSyncService.validateEndpointUrl('http://localhost:8123/api/webhook/ultra'),
        isNull,
      );
      expect(
        WebhookSyncService.validateEndpointUrl('http://127.0.0.1:3000/sync'),
        isNull,
      );
      expect(
        WebhookSyncService.validateEndpointUrl('http://192.168.1.50:8123/api/webhook/health'),
        isNull,
      );
      expect(
        WebhookSyncService.validateEndpointUrl('http://100.64.10.20:3456/api/health/sync'),
        isNull,
      );
      expect(
        WebhookSyncService.validateEndpointUrl('http://homeassistant.local:8123/webhook'),
        isNull,
      );
      expect(
        WebhookSyncService.validateEndpointUrl('http://mybox.tailnet.ts.net:3456/sync'),
        isNull,
      );

      // Public plaintext HTTP must be rejected to protect health data & Bearer token
      expect(
        WebhookSyncService.validateEndpointUrl('http://api.example.com/health/sync'),
        isNotNull,
      );
      expect(
        WebhookSyncService.validateEndpointUrl('ftp://192.168.1.10/upload'),
        isNotNull,
      );
      expect(
        WebhookSyncService.validateEndpointUrl('not-a-url'),
        isNotNull,
      );
    });

    test('persists config and auto-sync preference', () async {
      final svc = WebhookSyncService();
      await svc.loadConfig();
      expect(svc.autoSyncEnabled, isTrue);

      final rejected = await svc.saveConfig(
        baseUrl: 'http://public-insecure.example.com/sync',
        apiToken: 'tok123',
        deviceAlias: 'Ultra5 Pro',
      );
      expect(rejected, isFalse);
      expect(svc.isConfigured, isFalse);

      final saved = await svc.saveConfig(
        baseUrl: 'https://health.example.com/api/sync',
        apiToken: 'tok123',
        deviceAlias: 'Ultra5 Pro',
      );
      expect(saved, isTrue);
      expect(svc.baseUrl, 'https://health.example.com/api/sync');
      expect(svc.isConfigured, isTrue);

      await svc.setAutoSyncEnabled(false);

      final reloaded = WebhookSyncService();
      await reloaded.loadConfig();
      expect(reloaded.baseUrl, 'https://health.example.com/api/sync');
      expect(reloaded.apiToken, 'tok123');
      expect(reloaded.deviceAlias, 'Ultra5 Pro');
      expect(reloaded.autoSyncEnabled, isFalse);
      svc.dispose();
      reloaded.dispose();
    });

    test('migrates legacy SharedPreferences keys seamlessly', () async {
      SharedPreferences.setMockInitialValues({
        'nexo_base_url': 'http://100.64.0.1:3456/api/saude/sync',
        'nexo_api_token': 'legacy-token',
        'nexo_device_alias': 'Ultra5',
        'nexo_auto_sync': false,
      });

      final svc = WebhookSyncService();
      await svc.loadConfig();
      expect(svc.baseUrl, 'http://100.64.0.1:3456/api/saude/sync');
      expect(svc.apiToken, 'legacy-token');
      expect(svc.deviceAlias, 'Ultra5');
      expect(svc.autoSyncEnabled, isFalse);
      svc.dispose();
    });

    test('deduplicates offline queue entries by day', () async {
      final svc = WebhookSyncService();
      await svc.loadConfig();

      final day1Morning = WatchHealthSnapshot(
        capturedAt: DateTime(2026, 12, 24, 9, 0),
        activity: DailyActivityTotals(
          steps: 1200,
          caloriesKcal: 60,
          distanceKm: 0.9,
          heartRateBpm: 72,
          updatedAt: DateTime(2026, 12, 24, 9, 0),
        ),
      );
      final day1Afternoon = WatchHealthSnapshot(
        capturedAt: DateTime(2026, 12, 24, 15, 0),
        activity: DailyActivityTotals(
          steps: 6400,
          caloriesKcal: 310,
          distanceKm: 4.5,
          heartRateBpm: 78,
          updatedAt: DateTime(2026, 12, 24, 15, 0),
        ),
      );
      final day2 = WatchHealthSnapshot(
        capturedAt: DateTime(2026, 12, 25, 10, 0),
        activity: DailyActivityTotals(
          steps: 3000,
          caloriesKcal: 150,
          distanceKm: 2.1,
          heartRateBpm: 70,
          updatedAt: DateTime(2026, 12, 25, 10, 0),
        ),
      );

      await svc.enqueueSnapshot(day1Morning);
      expect(svc.pendingCount, 1);

      await svc.enqueueSnapshot(day1Afternoon);
      expect(svc.pendingCount, 1); // replaced same-day snapshot

      await svc.enqueueSnapshot(day2);
      expect(svc.pendingCount, 2);

      svc.dispose();
    });
  });
}
