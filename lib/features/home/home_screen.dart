import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/sos_event.dart';
import '../../core/models/trusted_contact.dart';
import '../../core/repositories/contacts_repository.dart';
import '../../core/repositories/safety_report_repository.dart';
import '../../core/services/background_service.dart';
import '../../core/services/quick_trigger_service.dart';
import '../../core/services/settings_service.dart';
import '../../core/services/voice_trigger_service.dart';
import '../../core/theme/app_theme.dart';

import '../community/community_map_screen.dart';
import '../contacts/contacts_screen.dart';
import '../journey/journey_card.dart';
import '../journey/journey_controller.dart';
import '../live/live_share_card.dart';
import '../privacy/privacy_screen.dart';
import '../settings/shake_settings_screen.dart';
import '../sos/shake_detector.dart';
import '../sos/sos_button.dart';
import '../sos/sos_history_screen.dart';
import '../sos/sos_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ShakeDetector _shake;

  bool _shakeEnabled = true;

  List<TrustedContact> _contacts = const [];

  StreamSubscription? _bgShakeSub;
  StreamSubscription? _contactsSub;

  bool _contactsBound = false;

  late final QuickTriggerService _quickTrigger;
  late final VoiceTriggerService _voice;

  bool _voiceListening = false;

  SettingsService get _settingsService =>
      context.read<SettingsService>();

  ContactsRepository? get _repo {
    try {
      return Provider.of<ContactsRepository>(
        context,
        listen: false,
      );
    } on ProviderNotFoundException {
      return null;
    }
  }

  SafetyReportRepository? get _safetyRepo {
    try {
      return Provider.of<SafetyReportRepository>(
        context,
        listen: false,
      );
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();

    final settings =
        context.read<SettingsService>().settings;

    _shakeEnabled = settings.shakeEnabled;

    _shake = ShakeDetector(
      onShake: _onShake,
      thresholdG: settings.thresholdG,
      requiredShakes: settings.requiredShakes,
    );

    if (_shakeEnabled) {
      _enableProtection();
    }

    _bgShakeSub = FlutterBackgroundService()
        .on('shake')
        .listen((_) {
      _onShake();
    });

    _quickTrigger = QuickTriggerService(
      onTrigger: _onShake,
    );

    _quickTrigger.init();

    _voice = VoiceTriggerService(
      accessKey: const String.fromEnvironment(
        'PICOVOICE_ACCESS_KEY',
      ),
    );

    if (settings.voiceTriggerEnabled) {
      _syncVoice(true);
    }
  }

  Future<void> _syncVoice(bool enabled) async {
    if (enabled &&
        !_voiceListening &&
        _voice.isConfigured) {
      final ok = await _voice.start(_onShake);

      _voiceListening = ok;
    } else if (!enabled && _voiceListening) {
      await _voice.stop();

      _voiceListening = false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final repo = _repo;

    if (repo != null && !_contactsBound) {
      _contactsBound = true;

      _contactsSub = repo.watch().listen((list) {
        if (!mounted) return;

        setState(() {
          _contacts = list;
        });
      });
    }

    final settings =
        Provider.of<SettingsService>(context).settings;

    _shake.configure(
      thresholdG: settings.thresholdG,
      requiredShakes: settings.requiredShakes,
    );

    context.read<SosController>().settings =
        settings;

    _syncVoice(
      settings.voiceTriggerEnabled,
    );

    try {
      Provider.of<JourneyController>(
        context,
        listen: false,
      ).onOverdue = _onJourneyOverdue;
    } on ProviderNotFoundException {
      // Journey provider is optional.
    }
  }

  Future<void> _refreshContacts() async {
    final repo = _repo;

    if (repo == null) {
      return;
    }

    try {
      final contacts = await repo.fetch();

      if (!mounted) {
        return;
      }

      setState(() {
        _contacts = contacts;
      });
    } catch (e) {
      debugPrint('Could not refresh trusted contacts: $e');
    }
  }

  void _onShake() {
    final sos =
        context.read<SosController>();

    final settings =
        _settingsService.settings;

    sos.trigger(
      SosTrigger.shake,
      _contacts,
      silent: settings.stealthMode,
      countdownSeconds:
          settings.countdownSeconds,
    );
  }

  void _onJourneyOverdue() {
    context.read<SosController>().trigger(
          SosTrigger.manual,
          _contacts,
          silent: true,
        );
  }

  Future<void> _enableProtection() async {
    _shake.start();

    try {
      await SafetyBackgroundService
          .startProtection();
    } catch (_) {}
  }

  void _disableProtection() {
    _shake.stop();

    SafetyBackgroundService
        .stopProtection();
  }

  @override
  void dispose() {
    _shake.stop();

    _bgShakeSub?.cancel();
    _contactsSub?.cancel();

    _quickTrigger.dispose();
    _voice.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sos =
        context.watch<SosController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Suraksha',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          // SHAKE PROTECTION
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _shakeEnabled
                    ? Icons.vibration
                    : Icons.vibration_outlined,
                size: 18,
              ),
              Switch(
                value: _shakeEnabled,
                onChanged: (value) {
                  setState(() {
                    _shakeEnabled = value;
                  });

                  _settingsService.update(
                    _settingsService.settings.copyWith(
                      shakeEnabled: value,
                    ),
                  );

                  if (value) {
                    _enableProtection();
                  } else {
                    _disableProtection();
                  }
                },
              ),
            ],
          ),

          // TRUSTED CONTACTS
          IconButton(
            icon: const Icon(
              Icons.group_outlined,
            ),
            tooltip: 'Trusted contacts',
            onPressed: () async {
              final repo = _repo;

              if (repo == null) {
                return;
              }

              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ContactsScreen(
                    repo: repo,
                  ),
                ),
              );

              if (!mounted) {
                return;
              }

              await _refreshContacts();
            },
          ),

          // COMMUNITY MAP
          if (_safetyRepo != null)
            IconButton(
              icon: const Icon(
                Icons.map_outlined,
              ),
              tooltip: 'Community safety map',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CommunityMapScreen(
                      repo: _safetyRepo!,
                    ),
                  ),
                );
              },
            ),

          // MORE MENU
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(
              Icons.more_vert,
            ),
            onSelected: (value) {
              if (value == 'history') {
                final controller =
                    context.read<SosController>();

                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SosHistoryScreen(
                      userId: controller.currentUserId,
                    ),
                  ),
                );
              } else if (value == 'settings') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        const ShakeSettingsScreen(),
                  ),
                );
              } else if (value == 'privacy') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        const PrivacyScreen(),
                  ),
                );
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'history',
                child: Row(
                  children: [
                    Icon(Icons.history),
                    SizedBox(width: 12),
                    Text('SOS History'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.tune),
                    SizedBox(width: 12),
                    Text('Shake Settings'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'privacy',
                child: Row(
                  children: [
                    Icon(Icons.privacy_tip_outlined),
                    SizedBox(width: 12),
                    Text('Privacy & Data'),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(width: 4),
        ],
      ),

      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(
            milliseconds: 300,
          ),
          child: sos.isCountingDown
              ? _CountdownView(
                  key: const ValueKey(
                    'countdown',
                  ),
                  remaining:
                      sos.countdownRemaining,
                )
              : sos.isActive
                  ? _ActiveView(
                      key: const ValueKey(
                        'active',
                      ),
                      event: sos.active!,
                    )
                  : _IdleView(
                      key: const ValueKey(
                        'idle',
                      ),
                      contacts: _contacts,
                    ),
        ),
      ),
    );
  }
}

// ============================================================
// IDLE VIEW
// ============================================================

class _IdleView extends StatelessWidget {
  const _IdleView({
    super.key,
    required this.contacts,
  });

  final List<TrustedContact> contacts;

  @override
  Widget build(BuildContext context) {
    final sos =
        context.read<SosController>();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight:
              MediaQuery.sizeOf(context).height -
                  180,
        ),
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppTheme.safeGreen
                    .withOpacity(0.12),
                borderRadius:
                    BorderRadius.circular(30),
              ),
              child: const Row(
                mainAxisSize:
                    MainAxisSize.min,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color:
                        AppTheme.safeGreen,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Protection Ready',
                    style: TextStyle(
                      color:
                          AppTheme.safeGreen,
                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 36),

            SosButton(
              onTriggered: () {
                sos.trigger(
                  SosTrigger.manual,
                  contacts,
                );
              },
            ),

            const SizedBox(height: 32),

            Text(
              'Need help?',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(
                    fontWeight:
                        FontWeight.w700,
                  ),
            ),

            const SizedBox(height: 8),

            const Text(
              'Hold the SOS button or shake your phone '
              'to alert your trusted contacts.',
              textAlign:
                  TextAlign.center,
            ),

            const SizedBox(height: 20),

            Card(
              child: ListTile(
                leading:
                    const CircleAvatar(
                  child: Icon(
                    Icons.people_outline,
                  ),
                ),
                title: const Text(
                  'Trusted Contacts',
                ),
                subtitle: Text(
                  '${contacts.length} contact(s) configured',
                ),
                trailing: Icon(
                  contacts.isEmpty
                      ? Icons.warning_amber
                      : Icons.check_circle,
                  color: contacts.isEmpty
                      ? Colors.orange
                      : AppTheme.safeGreen,
                ),
              ),
            ),

            const SizedBox(height: 16),

            const LiveShareCard(),

            const SizedBox(height: 12),

            const JourneyCard(),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// COUNTDOWN VIEW
// ============================================================

class _CountdownView
    extends StatelessWidget {
  const _CountdownView({
    super.key,
    required this.remaining,
  });

  final int remaining;

  @override
  Widget build(BuildContext context) {
    final sos =
        context.read<SosController>();

    return Center(
      child: SingleChildScrollView(
        padding:
            const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            Container(
              width: 140,
              height: 140,
              alignment:
                  Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.emergencyRed
                    .withOpacity(0.12),
                border: Border.all(
                  color:
                      AppTheme.emergencyRed,
                  width: 5,
                ),
              ),
              child: Text(
                '$remaining',
                style:
                    const TextStyle(
                  fontSize: 64,
                  fontWeight:
                      FontWeight.w900,
                  color:
                      AppTheme.emergencyRed,
                ),
              ),
            ),

            const SizedBox(height: 28),

            Text(
              'Sending SOS...',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(
                    fontWeight:
                        FontWeight.bold,
                  ),
            ),

            const SizedBox(height: 10),

            const Text(
              'Your emergency alert will activate '
              'when the countdown reaches zero.',
              textAlign:
                  TextAlign.center,
            ),

            const SizedBox(height: 28),

            SizedBox(
              width:
                  double.infinity,
              child:
                  FilledButton.tonalIcon(
                onPressed:
                    sos.cancelCountdown,
                icon: const Icon(
                  Icons.close,
                ),
                label: const Text(
                  "I'm safe — cancel SOS",
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// ACTIVE SOS VIEW
// ============================================================

class _ActiveView
    extends StatefulWidget {
  const _ActiveView({
    super.key,
    required this.event,
  });

  final SosEvent event;

  @override
  State<_ActiveView> createState() =>
      _ActiveViewState();
}

class _ActiveViewState
    extends State<_ActiveView> {
  Timer? _timer;

  Duration _elapsed =
      Duration.zero;

  @override
  void initState() {
    super.initState();

    _updateElapsed();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (!mounted) {
          return;
        }

        setState(() {
          _updateElapsed();
        });
      },
    );
  }

  void _updateElapsed() {
    _elapsed =
        DateTime.now().difference(
      widget.event.startedAt,
    );

    if (_elapsed.isNegative) {
      _elapsed =
          Duration.zero;
    }
  }

  String get _formattedDuration {
    final hours =
        _elapsed.inHours;

    final minutes =
        _elapsed.inMinutes
            .remainder(60);

    final seconds =
        _elapsed.inSeconds
            .remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _openGoogleMaps() async {
    final event = widget.event;

    if (event.lat == null || event.lng == null) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Location is not available yet.',
          ),
        ),
      );

      return;
    }

    final uri = Uri.parse(
      'https://maps.google.com/?q=${event.lat},${event.lng}',
    );

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!mounted) {
        return;
      }

      if (!opened) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open Google Maps.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not open map: $e',
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sos =
        context.watch<SosController>();

    final event =
        widget.event;

    final hasLocation =
        event.lat != null &&
            event.lng != null;

    return SingleChildScrollView(
      padding:
          const EdgeInsets.fromLTRB(
        20,
        18,
        20,
        30,
      ),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration:
                BoxDecoration(
              shape:
                  BoxShape.circle,
              color: AppTheme
                  .emergencyRed
                  .withOpacity(0.14),
              border: Border.all(
                color: AppTheme
                    .emergencyRed,
                width: 3,
              ),
            ),
            child: const Icon(
              Icons.warning_rounded,
              color: AppTheme
                  .emergencyRed,
              size: 58,
            ),
          ),

          const SizedBox(height: 18),

          Text(
            'EMERGENCY ACTIVE',
            textAlign:
                TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(
                  color: AppTheme
                      .emergencyRed,
                  fontWeight:
                      FontWeight.w900,
                ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Live tracking is active.\n'
            'Your trusted contacts have been notified.',
            textAlign:
                TextAlign.center,
          ),

          const SizedBox(height: 22),

          Container(
            width:
                double.infinity,
            padding:
                const EdgeInsets
                    .symmetric(
              horizontal: 16,
              vertical: 17,
            ),
            decoration:
                BoxDecoration(
              color: AppTheme
                  .emergencyRed
                  .withOpacity(0.08),
              borderRadius:
                  BorderRadius.circular(
                18,
              ),
              border: Border.all(
                color: AppTheme
                    .emergencyRed
                    .withOpacity(0.30),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons
                      .wifi_tethering,
                  color: AppTheme
                      .emergencyRed,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'LIVE TRACKING',
                    style:
                        TextStyle(
                      fontWeight:
                          FontWeight
                              .w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                _LiveDot(),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Card(
            child: ListTile(
              leading:
                  const CircleAvatar(
                child: Icon(
                  Icons.timer_outlined,
                ),
              ),
              title: const Text(
                'SOS Duration',
              ),
              trailing: Text(
                _formattedDuration,
                style:
                    const TextStyle(
                  fontSize: 21,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // EXTERNAL GOOGLE MAP
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius:
                  BorderRadius.circular(
                18,
              ),
              onTap: hasLocation
                  ? () =>
                      _openGoogleMaps()
                  : null,
              child: Ink(
                width:
                    double.infinity,
                height: 170,
                decoration:
                    BoxDecoration(
                  borderRadius:
                      BorderRadius
                          .circular(
                    18,
                  ),
                  color: Theme.of(
                    context,
                  )
                      .colorScheme
                      .surfaceContainerHighest,
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).dividerColor,
                  ),
                ),
                child: Column(
                  mainAxisAlignment:
                      MainAxisAlignment
                          .center,
                  children: [
                    Icon(
                      Icons.map_outlined,
                      size: 52,
                      color: hasLocation
                          ? Theme.of(
                              context,
                            )
                              .colorScheme
                              .primary
                          : Theme.of(
                              context,
                            )
                              .disabledColor,
                    ),

                    const SizedBox(
                      height: 8,
                    ),

                    const Text(
                      'Live Map',
                      style:
                          TextStyle(
                        fontSize: 18,
                        fontWeight:
                            FontWeight
                                .w700,
                      ),
                    ),

                    const SizedBox(
                      height: 4,
                    ),

                    Text(
                      hasLocation
                          ? 'Tap to open Google Maps'
                          : 'Waiting for GPS...',
                    ),

                    if (hasLocation) ...[
                      const SizedBox(
                        height: 8,
                      ),

                      const Row(
                        mainAxisSize:
                            MainAxisSize
                                .min,
                        children: [
                          Text(
                            'Open location',
                            style:
                                TextStyle(
                              fontWeight:
                                  FontWeight
                                      .w600,
                            ),
                          ),
                          SizedBox(
                            width: 5,
                          ),
                          Icon(
                            Icons
                                .open_in_new,
                            size: 17,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          if (hasLocation) ...[
            const SizedBox(height: 12),

            Card(
              child: ListTile(
                leading:
                    const CircleAvatar(
                  child: Icon(
                    Icons
                        .location_on_outlined,
                  ),
                ),
                title: const Text(
                  'Current Location',
                ),
                subtitle: Text(
                  '${event.lat!.toStringAsFixed(6)}, '
                  '${event.lng!.toStringAsFixed(6)}',
                ),
                trailing:
                    IconButton(
                  tooltip:
                      'Open Google Maps',
                  icon: const Icon(
                    Icons.open_in_new,
                  ),
                  onPressed: () {
                    _openGoogleMaps();
                  },
                ),
              ),
            ),
          ],

          if (event.batteryPct !=
              null) ...[
            const SizedBox(height: 12),

            Card(
              child: ListTile(
                leading:
                    const CircleAvatar(
                  child: Icon(
                    Icons.battery_full,
                  ),
                ),
                title: const Text(
                  'Battery',
                ),
                trailing: Text(
                  '${event.batteryPct}%',
                  style:
                      const TextStyle(
                    fontSize: 18,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          Card(
            child: ListTile(
              leading:
                  const CircleAvatar(
                child: Icon(
                  Icons
                      .notifications_active_outlined,
                ),
              ),
              title: const Text(
                'Emergency Alert',
              ),
              subtitle: Text(
                event.trigger ==
                        SosTrigger.shake
                    ? 'Triggered by phone shake'
                    : 'Triggered manually',
              ),
              trailing:
                  const Icon(
                Icons.check_circle,
                color: AppTheme
                    .safeGreen,
              ),
            ),
          ),

          if (sos.acks.isNotEmpty) ...[
            const SizedBox(height: 20),

            Align(
              alignment:
                  Alignment.centerLeft,
              child: Text(
                'Guardian responses',
                style: Theme.of(
                  context,
                )
                    .textTheme
                    .titleMedium
                    ?.copyWith(
                      fontWeight:
                          FontWeight
                              .bold,
                    ),
              ),
            ),

            const SizedBox(height: 8),

            for (final ack
                in sos.acks.take(3))
              Card(
                color: AppTheme
                    .safeGreen
                    .withOpacity(
                      0.12,
                    ),
                child: ListTile(
                  leading:
                      const Icon(
                    Icons.check_circle,
                    color: AppTheme
                        .safeGreen,
                  ),
                  title: Text(
                    ack.guardianName,
                  ),
                  subtitle: Text(
                    ack.response.label,
                  ),
                ),
              ),
          ],

          if (sos.alarmService
              .isActive) ...[
            const SizedBox(height: 18),

            SizedBox(
              width:
                  double.infinity,
              child:
                  OutlinedButton.icon(
                style:
                    OutlinedButton
                        .styleFrom(
                  foregroundColor:
                      AppTheme
                          .emergencyRed,
                  padding:
                      const EdgeInsets
                          .symmetric(
                    vertical: 15,
                  ),
                ),
                onPressed: () {
                  sos.alarmService
                      .stop();
                },
                icon: const Icon(
                  Icons.volume_off,
                ),
                label: const Text(
                  'Silence siren',
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          SizedBox(
            width:
                double.infinity,
            child:
                FilledButton.icon(
              style:
                  FilledButton.styleFrom(
                backgroundColor:
                    AppTheme.safeGreen,
                foregroundColor:
                    Colors.white,
                padding:
                    const EdgeInsets
                        .symmetric(
                  vertical: 17,
                ),
              ),
              onPressed:
                  sos.resolve,
              icon: const Icon(
                Icons
                    .check_circle_outline,
              ),
              label: const Text(
                "I'm safe now — stop sharing",
                style:
                    TextStyle(
                  fontSize: 16,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ============================================================
// LIVE STATUS DOT
// ============================================================

class _LiveDot
    extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() =>
      _LiveDotState();
}

class _LiveDotState
    extends State<_LiveDot>
    with
        SingleTickerProviderStateMixin {
  late final AnimationController
      _controller;

  @override
  void initState() {
    super.initState();

    _controller =
        AnimationController(
      vsync: this,
      duration: const Duration(
        milliseconds: 900,
      ),
      lowerBound: 0.45,
      upperBound: 1,
    )..repeat(
        reverse: true,
      );
  }

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 11,
        height: 11,
        decoration:
            const BoxDecoration(
          color:
              AppTheme.safeGreen,
          shape:
              BoxShape.circle,
        ),
      ),
    );
  }
}