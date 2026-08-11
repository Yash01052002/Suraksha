import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';

import '../../core/models/live_session.dart';
import '../../core/repositories/live_share_repository.dart';
import '../../core/services/location_service.dart';

/// Drives a proactive live-share session:
/// - starts location streaming
/// - mirrors points to the guardian-visible track
/// - auto-stops on expiry
/// - updates the visible countdown every second
/// - adapts the location update distance to battery level
class LiveShareController extends ChangeNotifier {
  LiveShareController({
    required this.repo,
    required this.locationService,
  });

  final LiveShareRepository repo;
  final LocationService locationService;

  final Battery _battery = Battery();

  LiveSession? _session;

  LiveSession? get session => _session;

  bool get isSharing => _session?.active ?? false;

  StreamSubscription? _posSub;

  Timer? _expiryTimer;

  Timer? _uiTicker;

  Future<void> start(
    ShareDuration choice,
  ) async {
    if (isSharing) {
      return;
    }

    final hasPermission =
        await locationService.ensurePermission(
      background: true,
    );

    if (!hasPermission) {
      return;
    }

    _session = await repo.start(
      duration: choice.duration,
    );

    notifyListeners();

    // ---------------------------------------------------------
    // LOCATION STREAM
    // ---------------------------------------------------------

    final filter =
        await _batteryAwareFilter();

    _posSub = locationService
        .liveStream(
          distanceFilterMeters: filter,
        )
        .listen(
      (pos) async {
        final currentSession =
            _session;

        if (currentSession == null) {
          return;
        }

        try {
          await repo.pushLocation(
            currentSession.id,
            pos,
          );
        } catch (error) {
          debugPrint(
            'Live share location update failed: $error',
          );
        }
      },
      onError: (error) {
        debugPrint(
          'Live share location stream error: $error',
        );
      },
    );

    // ---------------------------------------------------------
    // UI COUNTDOWN TICKER
    // ---------------------------------------------------------

    _uiTicker?.cancel();

    _uiTicker = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        final currentSession =
            _session;

        if (currentSession == null) {
          return;
        }

        final remaining =
            currentSession.remaining;

        if (remaining != null &&
            remaining.isNegative) {
          return;
        }

        notifyListeners();
      },
    );

    // ---------------------------------------------------------
    // AUTO EXPIRY
    // ---------------------------------------------------------

    final duration =
        choice.duration;

    if (duration != null) {
      _expiryTimer?.cancel();

      _expiryTimer = Timer(
        duration,
        () async {
          await stop();
        },
      );
    }
  }

  Future<void> stop() async {
    final currentSession =
        _session;

    if (currentSession == null) {
      return;
    }

    await _posSub?.cancel();
    _posSub = null;

    _expiryTimer?.cancel();
    _expiryTimer = null;

    _uiTicker?.cancel();
    _uiTicker = null;

    try {
      await repo.stop(
        currentSession.id,
      );
    } catch (error) {
      debugPrint(
        'Could not stop live share: $error',
      );
    }

    _session = null;

    notifyListeners();
  }

  /// Widen the distance filter as battery drops,
  /// reducing GPS/network activity during long shares.
  Future<int> _batteryAwareFilter() async {
    try {
      final level =
          await _battery.batteryLevel;

      if (level <= 15) {
        return 60;
      }

      if (level <= 35) {
        return 30;
      }

      return 15;
    } catch (_) {
      return 20;
    }
  }

  @override
  void dispose() {
    _posSub?.cancel();

    _expiryTimer?.cancel();

    _uiTicker?.cancel();

    super.dispose();
  }
}