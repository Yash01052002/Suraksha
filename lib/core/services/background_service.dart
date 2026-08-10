import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'settings_service.dart';

/// Configures and runs the Android foreground service
/// and iOS background handler.
///
/// Keeps:
/// - live location streaming
/// - shake detection
///
/// active while the app is backgrounded or the screen is locked.
///
/// Communication with the UI isolate uses:
///
/// service.invoke(...)
/// service.on(...)
///
/// Background service emits:
/// - `position`
/// - `shake`
///
/// UI isolate sends:
/// - `startShare`
/// - `stopShare`
/// - `stopService`
/// - `setForeground`
class SafetyBackgroundService {
  static const String _channelId =
      'suraksha_foreground';

  static const int _notifId = 8801;

  static Future<void> initialize() async {
    final service =
        FlutterBackgroundService();

    // Android needs a notification channel
    // for the persistent foreground notification.
    final notifications =
        FlutterLocalNotificationsPlugin();

    await notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            'Suraksha protection',
            description:
                'Keeps location sharing and shake-to-alert active.',
            importance: Importance.low,
          ),
        );

    await service.configure(
      androidConfiguration:
          AndroidConfiguration(
        onStart: onStart,
        isForegroundMode: true,
        autoStart: false,
        notificationChannelId:
            _channelId,
        initialNotificationTitle:
            'Suraksha is protecting you',
        initialNotificationContent:
            'Shake-to-alert is on.',
        foregroundServiceNotificationId:
            _notifId,
      ),

      iosConfiguration:
          IosConfiguration(
        onForeground: onStart,
        onBackground:
            _onIosBackground,
        autoStart: false,
      ),
    );
  }

  static Future<bool> startProtection() {
    return FlutterBackgroundService()
        .startService();
  }

  static void stopProtection() {
    FlutterBackgroundService()
        .invoke('stopService');
  }
}

@pragma('vm:entry-point')
Future<bool> _onIosBackground(
  ServiceInstance service,
) async {
  DartPluginRegistrant
      .ensureInitialized();

  // iOS allows only limited background execution.
  // Return true to indicate background work was handled.
  return true;
}

/// Entry point running inside the background isolate.
@pragma('vm:entry-point')
void onStart(
  ServiceInstance service,
) {
  DartPluginRegistrant
      .ensureInitialized();

  StreamSubscription<Position>?
      positionSubscription;

  StreamSubscription<AccelerometerEvent>?
      accelerometerSubscription;

  // ==========================================================
  // SHAKE DETECTION
  // ==========================================================

  const double gravity = 9.80665;

  double thresholdG = 2.7;
  int requiredShakes = 3;

  // Load the same sensitivity values configured
  // from the application's settings screen.
  SettingsService.readRaw().then(
    (settings) {
      thresholdG =
          settings.thresholdG;

      requiredShakes =
          settings.requiredShakes;
    },
  );

  final List<DateTime> spikeTimes =
      <DateTime>[];

  DateTime? lastSpike;
  DateTime? firedAt;

  accelerometerSubscription =
      accelerometerEventStream().listen(
    (event) {
      final magnitude = sqrt(
        event.x * event.x +
            event.y * event.y +
            event.z * event.z,
      );

      final gForce =
          (magnitude - gravity).abs() /
              gravity;

      if (gForce < thresholdG) {
        return;
      }

      final now = DateTime.now();

      // Prevent repeated SOS triggers immediately
      // after one shake sequence fires.
      if (firedAt != null &&
          now.difference(firedAt!) <
              const Duration(
                seconds: 3,
              )) {
        return;
      }

      // Ignore accelerometer spikes that occur
      // too close together.
      if (lastSpike != null &&
          now.difference(lastSpike!) <
              const Duration(
                milliseconds: 120,
              )) {
        return;
      }

      lastSpike = now;

      spikeTimes.add(now);

      spikeTimes.removeWhere(
        (time) =>
            now.difference(time) >
            const Duration(
              milliseconds: 1200,
            ),
      );

      if (spikeTimes.length >=
          requiredShakes) {
        spikeTimes.clear();

        firedAt = now;

        // Notify the UI isolate.
        // The UI performs the complete SOS workflow.
        service.invoke(
          'shake',
        );
      }
    },
    onError: (error) {
      // Background sensor failure should not
      // crash the foreground service.
    },
  );

  // ==========================================================
  // LIVE LOCATION
  // ==========================================================

  void startLocation() {
    positionSubscription?.cancel();

    positionSubscription =
        Geolocator.getPositionStream(
      locationSettings:
          const LocationSettings(
        accuracy:
            LocationAccuracy.high,
        distanceFilter: 15,
      ),
    ).listen(
      (position) {
        service.invoke(
          'position',
          {
            'lat':
                position.latitude,
            'lng':
                position.longitude,
            'speed':
                position.speed,
            'accuracy':
                position.accuracy,
            'ts': DateTime.now()
                .toIso8601String(),
          },
        );
      },
      onError: (error) {
        // Location errors are intentionally
        // non-fatal for the service.
      },
    );
  }

  // ==========================================================
  // COMMANDS FROM UI ISOLATE
  // ==========================================================

  service
      .on('startShare')
      .listen(
    (_) {
      startLocation();
    },
  );

  service
      .on('stopShare')
      .listen(
    (_) async {
      await positionSubscription
          ?.cancel();

      positionSubscription = null;
    },
  );

  service
      .on('stopService')
      .listen(
    (_) async {
      await positionSubscription
          ?.cancel();

      positionSubscription = null;

      await accelerometerSubscription
          ?.cancel();

      accelerometerSubscription =
          null;

      await service.stopSelf();
    },
  );

  // ==========================================================
  // ANDROID FOREGROUND MODE
  // ==========================================================

  if (service
      is AndroidServiceInstance) {
    service
        .on('setForeground')
        .listen(
      (_) {
        service
            .setAsForegroundService();
      },
    );
  }
}