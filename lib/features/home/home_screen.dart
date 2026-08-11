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
    final sos = context.watch<SosController>();

    Future<void> openContacts() async {
      final repo = _repo;
      if (repo == null) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ContactsScreen(repo: repo),
        ),
      );

      if (!mounted) return;
      await _refreshContacts();
    }

    void openCommunity() {
      final repo = _safetyRepo;
      if (repo == null) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CommunityMapScreen(repo: repo),
        ),
      );
    }

    void openHistory() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SosHistoryScreen(
            userId: sos.currentUserId,
          ),
        ),
      );
    }

    void openSettings() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const ShakeSettingsScreen(),
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        toolbarHeight: 72,
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                gradient: AppTheme.brandGradient,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shield_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Suraksha',
              style: TextStyle(
                color: AppTheme.brandPink,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        actions: [
          if (!sos.isActive && !sos.isCountingDown)
            Tooltip(
              message: _shakeEnabled
                  ? 'Protection enabled'
                  : 'Protection disabled',
              child: Switch(
                value: _shakeEnabled,
                onChanged: (value) {
                  setState(() => _shakeEnabled = value);
                  _settingsService.update(
                    _settingsService.settings.copyWith(
                      shakeEnabled: value,
                    ),
                  );
                  value ? _enableProtection() : _disableProtection();
                },
              ),
            ),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (value) {
              switch (value) {
                case 'contacts':
                  openContacts();
                  break;
                case 'history':
                  openHistory();
                  break;
                case 'settings':
                  openSettings();
                  break;
                case 'privacy':
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PrivacyScreen(),
                    ),
                  );
                  break;
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'contacts',
                child: ListTile(
                  leading: Icon(Icons.people_alt_outlined),
                  title: Text('Trusted contacts'),
                ),
              ),
              PopupMenuItem(
                value: 'history',
                child: ListTile(
                  leading: Icon(Icons.history_rounded),
                  title: Text('SOS history'),
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  leading: Icon(Icons.tune_rounded),
                  title: Text('Protection settings'),
                ),
              ),
              PopupMenuItem(
                value: 'privacy',
                child: ListTile(
                  leading: Icon(Icons.privacy_tip_outlined),
                  title: Text('Privacy & data'),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: AppTheme.darkBackgroundGradient,
        ),
        child: SafeArea(
          top: false,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: sos.isCountingDown
                ? _CountdownView(
                    key: const ValueKey('countdown'),
                    remaining: sos.countdownRemaining,
                  )
                : sos.isActive
                    ? _ActiveView(
                        key: const ValueKey('active'),
                        event: sos.active!,
                      )
                    : _IdleView(
                        key: const ValueKey('idle'),
                        contacts: _contacts,
                        shakeEnabled: _shakeEnabled,
                        onContactsTap: openContacts,
                        onCommunityTap: openCommunity,
                        onHistoryTap: openHistory,
                        onSettingsTap: openSettings,
                      ),
          ),
        ),
      ),
      bottomNavigationBar: (!sos.isActive && !sos.isCountingDown)
          ? NavigationBar(
              selectedIndex: 0,
              onDestinationSelected: (index) {
                switch (index) {
                  case 1:
                    openContacts();
                    break;
                  case 2:
                    openCommunity();
                    break;
                  case 3:
                    openHistory();
                    break;
                  case 4:
                    openSettings();
                    break;
                }
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_outline),
                  selectedIcon: Icon(Icons.people_rounded),
                  label: 'Contacts',
                ),
                NavigationDestination(
                  icon: Icon(Icons.map_outlined),
                  selectedIcon: Icon(Icons.map_rounded),
                  label: 'Map',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history_outlined),
                  selectedIcon: Icon(Icons.history_rounded),
                  label: 'History',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined),
                  selectedIcon: Icon(Icons.tune_rounded),
                  label: 'Settings',
                ),
              ],
            )
          : null,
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
    required this.shakeEnabled,
    required this.onContactsTap,
    required this.onCommunityTap,
    required this.onHistoryTap,
    required this.onSettingsTap,
  });

  final List<TrustedContact> contacts;
  final bool shakeEnabled;
  final VoidCallback onContactsTap;
  final VoidCallback onCommunityTap;
  final VoidCallback onHistoryTap;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final sos = context.read<SosController>();
    final settings = context.watch<SettingsService>().settings;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 104),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProtectionHero(
            shakeEnabled: shakeEnabled,
            voiceEnabled: settings.voiceTriggerEnabled,
          ),
          const SizedBox(height: 22),
          Center(
            child: _PremiumSosButton(
              onTriggered: () {
                sos.trigger(
                  SosTrigger.manual,
                  contacts,
                  silent: settings.stealthMode,
                  countdownSeconds: settings.countdownSeconds,
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Press and hold for emergency help',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              const Expanded(
                child: _StatusCard(
                  icon: Icons.location_on_rounded,
                  iconColor: AppTheme.safeGreen,
                  title: 'Live Location',
                  value: 'Ready',
                  subtitle: 'GPS emergency sharing',
                  onTap: null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatusCard(
                  icon: Icons.people_alt_rounded,
                  iconColor: AppTheme.brandPurple,
                  title: 'Trusted Contacts',
                  value: '${contacts.length}',
                  subtitle: contacts.isEmpty
                      ? 'Add trusted contacts'
            : '${contacts.length} guardian${contacts.length == 1 ? '' : 's'} ready',
              onTap: onContactsTap,
      ),
    ),
  ],
),
          const SizedBox(height: 26),
          const _SectionTitle(
            title: 'Safety tools',
            subtitle: 'Protection features ready when you need them',
          ),
          const SizedBox(height: 12),
          const LiveShareCard(),
          const SizedBox(height: 12),
          const JourneyCard(),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _QuickTool(
                  icon: Icons.vibration_rounded,
                  label: 'Shake',
                  active: shakeEnabled,
                  onTap: onSettingsTap,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickTool(
                  icon: Icons.mic_rounded,
                  label: 'Voice',
                  active: settings.voiceTriggerEnabled,
                  onTap: onSettingsTap,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickTool(
                  icon: Icons.map_rounded,
                  label: 'Community',
                  active: true,
                  onTap: onCommunityTap,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickTool(
                  icon: Icons.history_rounded,
                  label: 'History',
                  active: true,
                  onTap: onHistoryTap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.brandPurple.withOpacity(0.18),
                  AppTheme.brandPink.withOpacity(0.10),
                ],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.divider),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.verified_user_rounded,
                  color: AppTheme.brandPink,
                  size: 30,
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your safety. Your control.',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Suraksha keeps emergency tools close without getting in your way.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProtectionHero extends StatelessWidget {
  const _ProtectionHero({
    required this.shakeEnabled,
    required this.voiceEnabled,
  });

  final bool shakeEnabled;
  final bool voiceEnabled;

  @override
  Widget build(BuildContext context) {
    final protectionOn = shakeEnabled || voiceEnabled;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.divider),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandPurple.withOpacity(0.08),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: protectionOn
                  ? AppTheme.brandGradient
                  : null,
              color: protectionOn ? null : AppTheme.surfaceSoft,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Icon(
              protectionOn
                  ? Icons.shield_rounded
                  : Icons.shield_outlined,
              color: protectionOn ? Colors.white : AppTheme.textMuted,
              size: 29,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  protectionOn ? 'Protection Ready' : 'Protection Paused',
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  protectionOn
                      ? 'Emergency triggers are standing by'
                      : 'Enable shake or voice protection',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: protectionOn
                  ? AppTheme.safeGreen
                  : AppTheme.textMuted,
              shape: BoxShape.circle,
              boxShadow: protectionOn
                  ? [
                      BoxShadow(
                        color: AppTheme.safeGreen.withOpacity(0.5),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _PremiumSosButton extends StatefulWidget {
  const _PremiumSosButton({required this.onTriggered});

  final VoidCallback onTriggered;

  @override
  State<_PremiumSosButton> createState() => _PremiumSosButtonState();
}

class _PremiumSosButtonState extends State<_PremiumSosButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
      lowerBound: 0,
      upperBound: 1,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Emergency SOS. Press and hold to activate.',
      child: GestureDetector(
        onLongPress: widget.onTriggered,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) {
            return Container(
              width: 236 + (_pulse.value * 8),
              height: 236 + (_pulse.value * 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.emergencyRed.withOpacity(
                      0.20 + (_pulse.value * 0.12),
                    ),
                    blurRadius: 34 + (_pulse.value * 18),
                    spreadRadius: 7 + (_pulse.value * 6),
                  ),
                ],
                border: Border.all(
                  color: AppTheme.emergencyRed.withOpacity(0.18),
                  width: 1,
                ),
              ),
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppTheme.emergencyGradient,
                  border: Border.all(
                    color: const Color(0xFFFFA0AE),
                    width: 4,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x77000000),
                      blurRadius: 22,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'SOS',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 54,
                        letterSpacing: -1,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'HOLD TO ALERT',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        height: 145,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: iconColor),
                ),
                const Spacer(),
                Text(
                  value,
                  style: TextStyle(
                    color: iconColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              title,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(color: AppTheme.textMuted),
        ),
      ],
    );
  }
}

class _QuickTool extends StatelessWidget {
  const _QuickTool({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: active ? AppTheme.brandPink : AppTheme.textMuted,
              size: 25,
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// COUNTDOWN VIEW
// ============================================================

class _CountdownView extends StatelessWidget {
  const _CountdownView({
    super.key,
    required this.remaining,
  });

  final int remaining;

  @override
  Widget build(BuildContext context) {
    final sos = context.read<SosController>();

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: AppTheme.emergencyRed,
              size: 52,
            ),
            const SizedBox(height: 18),
            const Text(
              'Emergency countdown',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your SOS will be sent when the timer reaches zero.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 32),
            Container(
              width: 190,
              height: 190,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppTheme.emergencyGradient,
                border: Border.all(
                  color: const Color(0xFFFF9AAA),
                  width: 5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.emergencyRed.withOpacity(0.28),
                    blurRadius: 40,
                    spreadRadius: 12,
                  ),
                ],
              ),
              child: Text(
                '$remaining',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 78,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 34),
            OutlinedButton.icon(
              onPressed: sos.cancelCountdown,
              icon: const Icon(Icons.close_rounded),
              label: const Text("I'm safe — cancel SOS"),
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
    final sos = context.watch<SosController>();
    final event = widget.event;
    final hasLocation = event.lat != null && event.lng != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: AppTheme.emergencyGradient,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.emergencyRed.withOpacity(0.22),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.sos_rounded, color: Colors.white, size: 30),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SOS ACTIVE',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          letterSpacing: 0.6,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Your trusted contacts have been notified',
                        style: TextStyle(color: Color(0xFFFFE8EC)),
                      ),
                    ],
                  ),
                ),
                Text(
                  _formattedDuration,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: hasLocation ? _openGoogleMaps : null,
              child: Ink(
                height: 220,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppTheme.divider),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 74,
                      height: 74,
                      decoration: BoxDecoration(
                        color: AppTheme.infoBlue.withOpacity(0.13),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        hasLocation
                            ? Icons.location_on_rounded
                            : Icons.location_searching_rounded,
                        color: hasLocation
                            ? AppTheme.infoBlue
                            : AppTheme.textMuted,
                        size: 38,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      hasLocation ? 'Live location is active' : 'Finding your location…',
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      hasLocation
                          ? '${event.lat!.toStringAsFixed(6)}, ${event.lng!.toStringAsFixed(6)}'
                          : 'Keep GPS enabled for emergency tracking',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    if (hasLocation) ...[
                      const SizedBox(height: 12),
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Open in Google Maps',
                            style: TextStyle(
                              color: AppTheme.brandPink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(width: 5),
                          Icon(
                            Icons.open_in_new_rounded,
                            size: 16,
                            color: AppTheme.brandPink,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _EmergencyInfoCard(
                  icon: Icons.wifi_tethering_rounded,
                  color: AppTheme.safeGreen,
                  label: 'Live tracking',
                  value: hasLocation ? 'Active' : 'Connecting',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _EmergencyInfoCard(
                  icon: Icons.battery_full_rounded,
                  color: AppTheme.warningAmber,
                  label: 'Battery',
                  value: event.batteryPct == null ? '—' : '${event.batteryPct}%',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _EmergencyInfoCard(
            icon: Icons.notifications_active_rounded,
            color: AppTheme.emergencyRed,
            label: 'Emergency trigger',
            value: event.trigger == SosTrigger.shake
                ? 'Triggered by shake'
                : 'Triggered manually',
          ),
          if (sos.acks.isNotEmpty) ...[
            const SizedBox(height: 22),
            const _SectionTitle(
              title: 'Guardian responses',
              subtitle: 'People who have responded to your SOS',
            ),
            const SizedBox(height: 10),
            for (final ack in sos.acks.take(3))
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.divider),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppTheme.safeGreen.withOpacity(0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: AppTheme.safeGreen,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ack.guardianName,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            ack.response.label,
                            style: const TextStyle(color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 20),
          if (sos.alarmService.isActive) ...[
            OutlinedButton.icon(
              onPressed: sos.alarmService.stop,
              icon: const Icon(Icons.volume_off_rounded),
              label: const Text('Silence siren'),
            ),
            const SizedBox(height: 10),
          ],
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.safeGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: sos.resolve,
            icon: const Icon(Icons.verified_rounded),
            label: const Text("I'm safe now — stop sharing"),
          ),
        ],
      ),
    );
  }
}

class _EmergencyInfoCard extends StatelessWidget {
  const _EmergencyInfoCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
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