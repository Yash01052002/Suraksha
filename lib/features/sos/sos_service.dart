import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/ack.dart';
import '../../core/models/sos_event.dart';
import '../../core/models/sos_settings.dart';
import '../../core/models/trusted_contact.dart';
import '../../core/services/alarm_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/media_service.dart';

/// Orchestrates an SOS:
/// - captures location
/// - captures battery level
/// - creates an SOS event
/// - sends it through the configured gateway
/// - opens SMS fallback
/// - starts live location sharing
/// - watches guardian acknowledgements
abstract class AlertGateway {
  /// Push a rich alert to guardians.
  /// Returns the created SOS event id.
  Future<String> dispatch(
    SosEvent event,
    List<TrustedContact> contacts,
  );

  /// Push a live location update for an active event.
  Future<void> pushLocation(
    String eventId,
    Position pos,
  );

  /// Mark an event resolved/cancelled.
  Future<void> updateStatus(
    String eventId,
    SosStatus status,
  );

  /// Attach uploaded evidence such as audio.
  Future<void> attachMedia(
    String eventId,
    String type,
    String url,
  );

  /// Watch guardian acknowledgements.
  Stream<List<Ack>> watchAcks(String eventId);

  /// Record a guardian response.
  Future<void> acknowledge(
    String eventId,
    Ack ack,
  );
}

class SosController extends ChangeNotifier {
  static const MethodChannel _vibrationChannel =
      MethodChannel('suraksha/vibration');

  SosController({
    required this.gateway,
    required this.locationService,
    required this.currentUserId,
    this.settings = const SosSettings(),
    MediaService? mediaService,
    AlarmService? alarmService,
  })  : mediaService = mediaService ?? MediaService(),
        alarmService = alarmService ?? AlarmService();

  final AlertGateway gateway;
  final LocationService locationService;
  final String currentUserId;

  final MediaService mediaService;
  final AlarmService alarmService;

  /// Latest SOS settings.
  SosSettings settings;

  final Battery _battery = Battery();

  SosEvent? _active;

  SosEvent? get active => _active;

  bool get isActive =>
      _active?.status == SosStatus.active;

  bool _isFiring = false;

  /// Guardian acknowledgements for the current SOS.
  List<Ack> _acks = const [];

  List<Ack> get acks => _acks;

  StreamSubscription? _liveSub;

  StreamSubscription<List<Ack>>? _ackSub;

  /// Countdown before an SOS actually fires.
  Timer? _countdown;

  int _countdownRemaining = 0;

  int get countdownRemaining =>
      _countdownRemaining;

  bool get isCountingDown =>
      _countdown?.isActive ?? false;

  /// Begin an SOS.
  ///
  /// In silent/stealth mode the countdown can be skipped.
  Future<void> trigger(
    SosTrigger trigger,
    List<TrustedContact> contacts, {
    bool silent = false,
    int countdownSeconds = 5,
  }) async {
    if (isActive ||
        isCountingDown ||
        _isFiring) {
      return;
    }

    if (silent || countdownSeconds <= 0) {
      await _fire(
        trigger,
        contacts,
      );

      return;
    }

    _countdownRemaining =
        countdownSeconds;

    notifyListeners();

    _countdown = Timer.periodic(
      const Duration(seconds: 1),
      (timer) async {
        _countdownRemaining--;

        notifyListeners();

        if (_countdownRemaining <= 0) {
          timer.cancel();

          _countdown = null;

          await _fire(
            trigger,
            contacts,
          );
        }
      },
    );
  }

  /// Cancel an SOS before the countdown finishes.
  void cancelCountdown() {
    _countdown?.cancel();

    _countdown = null;

    _countdownRemaining = 0;

    notifyListeners();
  }

  /// Actually fire the SOS.
  Future<void> _fire(
    SosTrigger trigger,
    List<TrustedContact> contacts,
  ) async {
    if (_isFiring || isActive) {
      return;
    }

    _isFiring = true;

    notifyListeners();

    debugPrint(
      '========== SOS _fire() STARTED ==========',
    );

    _countdown?.cancel();

    _countdown = null;

    _countdownRemaining = 0;

    Position? pos;

    try {
      await locationService.ensurePermission();

      pos =
          await locationService.currentFix();
    } catch (e) {
      debugPrint(
        'Could not obtain location: $e',
      );
    }

    final battery =
        await _safeBattery();

    // Native SOS vibration.
    try {
      await _vibrationChannel.invokeMethod(
        'vibrateSos',
      );

      debugPrint(
        'SOS native vibration executed',
      );
    } catch (e) {
      debugPrint(
        'SOS native vibration failed: $e',
      );
    }

    final event = SosEvent(
      id: '',
      userId: currentUserId,
      trigger: trigger,
      startedAt: DateTime.now(),
      status: SosStatus.active,
      lat: pos?.latitude,
      lng: pos?.longitude,
      batteryPct: battery,
      escalationMinutes:
          settings.escalationMinutes,
    );

    String eventId;

    try {
      eventId = await gateway.dispatch(
        event,
        contacts,
      );

      debugPrint(
        'SOS dispatched successfully: $eventId',
      );
    } catch (e) {
      debugPrint(
        'SOS dispatch failed: $e',
      );

      eventId =
          'local-${DateTime.now().millisecondsSinceEpoch}';
    }

    // SMS fallback.
    try {
      await _smsFallback(
        contacts,
        pos,
        eventId,
      );
    } catch (e) {
      debugPrint(
        'SMS fallback error: $e',
      );
    }

    _active = SosEvent(
      id: eventId,
      userId: event.userId,
      trigger: event.trigger,
      startedAt: event.startedAt,
      status: SosStatus.active,
      lat: event.lat,
      lng: event.lng,
      batteryPct: event.batteryPct,
    );

    _acks = const [];

    _isFiring = false;

    notifyListeners();

    // Only start Firestore live operations if we received
    // a real backend event id.
    if (!eventId.startsWith('local-')) {
      _startLiveShare(eventId);

      _watchAcks(eventId);
    }

    // Start siren unless stealth mode is enabled.
    if (settings.sirenOnSos &&
        !settings.stealthMode) {
      alarmService.start();
    }

    // Capture audio evidence if enabled.
    if (settings.captureAudioOnSos &&
        !eventId.startsWith('local-')) {
      _captureEvidence(eventId);
    }
  }

  /// Watch guardian responses.
  void _watchAcks(
    String eventId,
  ) {
    _ackSub?.cancel();

    _ackSub = gateway
        .watchAcks(eventId)
        .listen(
      (list) {
        _acks = list;

        notifyListeners();
      },
      onError: (error) {
        debugPrint(
          'Guardian acknowledgement stream error: $error',
        );
      },
    );
  }

  /// Record and upload SOS audio evidence.
  Future<void> _captureEvidence(
    String eventId,
  ) async {
    try {
      final url =
          await mediaService.recordAndUploadAudio(
        userId: currentUserId,
        eventId: eventId,
      );

      if (url != null) {
        await gateway.attachMedia(
          eventId,
          'audio',
          url,
        );
      }
    } catch (e) {
      debugPrint(
        'Evidence capture failed: $e',
      );
    }
  }

  /// Start continuously sharing location.
  void _startLiveShare(
    String eventId,
  ) {
    _liveSub?.cancel();

    _liveSub =
        locationService.liveStream().listen(
      (pos) async {
        try {
          await gateway.pushLocation(
            eventId,
            pos,
          );
        } catch (e) {
          debugPrint(
            'Live location update failed: $e',
          );
        }
      },
      onError: (error) {
        debugPrint(
          'Live location stream error: $error',
        );
      },
    );
  }

  /// Open the phone's SMS application with an emergency
  /// message already filled in.
  ///
  /// The user still presses Send in the SMS application.
  Future<void> _smsFallback(
    List<TrustedContact> contacts,
    Position? pos,
    String eventId,
  ) async {
    if (contacts.isEmpty) {
      debugPrint(
        'SMS fallback stopped: no trusted contacts.',
      );

      return;
    }

    // Sort trusted contacts by priority.
    final sorted = [...contacts]
      ..sort(
        (a, b) =>
            a.priority.compareTo(
          b.priority,
        ),
      );

    // For now send to the highest-priority contact.
    final number =
        sorted.first.phone.trim();

    if (number.isEmpty) {
      debugPrint(
        'SMS fallback stopped: contact has no phone number.',
      );

      return;
    }

    final mapLink = pos != null
    ? 'https://maps.google.com/?q=${pos.latitude},${pos.longitude}'
    : 'Location unavailable';

    final trackingLink =
    'https://suraksha-4a1cc.web.app/e/$eventId';

    final message =
    'SOS! I need help.\n\n'
    'Track my live location:\n$trackingLink\n\n'
    'Current location:\n$mapLink\n\n'
    'Sent via Suraksha';
    /*
     * IMPORTANT:
     *
     * Uri.encodeComponent() encodes the message explicitly.
     *
     * This avoids the previous problem where spaces appeared
     * as "+" characters inside the Samsung Messages composer.
     */
    final encodedMessage =
        Uri.encodeComponent(message);

    final uri = Uri.parse(
      'sms:$number?body=$encodedMessage',
    );

    debugPrint(
      'Opening SMS composer: $uri',
    );

    try {
      final opened =
          await launchUrl(
        uri,
        mode:
            LaunchMode.externalApplication,
      );

      if (!opened) {
        debugPrint(
          'Could not open the SMS application.',
        );
      }
    } catch (e) {
      debugPrint(
        'SMS fallback failed: $e',
      );
    }
  }

  /// Resolve the currently active SOS.
  Future<void> resolve() async {
    final event = _active;

    if (event == null) {
      return;
    }

    // Stop location updates.
    await _liveSub?.cancel();

    _liveSub = null;

    // Stop guardian acknowledgement listener.
    await _ackSub?.cancel();

    _ackSub = null;

    // Stop native vibration.
    try {
      await _vibrationChannel.invokeMethod(
        'stopVibration',
      );

      debugPrint(
        'SOS vibration stopped',
      );
    } catch (e) {
      debugPrint(
        'Failed to stop vibration: $e',
      );
    }

    // Stop siren.
    try {
      await alarmService.stop();
    } catch (e) {
      debugPrint(
        'Failed to stop SOS alarm: $e',
      );
    }

    // Tell Firebase that the user is safe.
    if (!event.id.startsWith('local-')) {
      try {
        await gateway.updateStatus(
          event.id,
          SosStatus.resolved,
        );

        debugPrint(
          'SOS marked as resolved: ${event.id}',
        );
      } catch (e) {
        debugPrint(
          'Failed to update SOS status: $e',
        );
      }
    }

    _active = null;

    _acks = const [];

    notifyListeners();
  }

  /// Read the phone battery level safely.
  Future<int?> _safeBattery() async {
    try {
      return await _battery.batteryLevel;
    } catch (e) {
      debugPrint(
        'Could not read battery level: $e',
      );

      return null;
    }
  }

  @override
  void dispose() {
    _countdown?.cancel();

    _liveSub?.cancel();

    _ackSub?.cancel();

    alarmService.dispose();

    super.dispose();
  }
}