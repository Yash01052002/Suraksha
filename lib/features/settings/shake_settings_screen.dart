import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/sos_settings.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../sos/shake_detector.dart';

/// Allows the user to:
/// - calibrate shake sensitivity
/// - choose how many shakes are required
/// - configure SOS countdown
/// - enable stealth mode
/// - configure evidence/siren behavior
/// - configure escalation
/// - enable voice triggering
class ShakeSettingsScreen
    extends StatefulWidget {
  const ShakeSettingsScreen({
    super.key,
  });

  @override
  State<ShakeSettingsScreen>
      createState() =>
          _ShakeSettingsScreenState();
}

class _ShakeSettingsScreenState
    extends State<ShakeSettingsScreen> {
  late ShakeDetector _tester;

  int _spikes = 0;
  bool _fired = false;

  @override
  void initState() {
    super.initState();

    final settings =
        context
            .read<SettingsService>()
            .settings;

    _tester = ShakeDetector(
      thresholdG:
          settings.thresholdG,
      requiredShakes:
          settings.requiredShakes,
      onSpike: (count) {
        if (!mounted) {
          return;
        }

        setState(() {
          _spikes = count;
          _fired = false;
        });
      },
      onShake: () {
        if (!mounted) {
          return;
        }

        setState(() {
          _fired = true;
          _spikes = 0;
        });
      },
    )..start();
  }

  @override
  void dispose() {
    _tester.stop();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final service =
        context.watch<SettingsService>();

    final settings =
        service.settings;

    void save(
      SosSettings next,
    ) {
      service.update(next);

      _tester.configure(
        thresholdG:
            next.thresholdG,
        requiredShakes:
            next.requiredShakes,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Shake to alert',
        ),
      ),
      body: ListView(
        padding:
            const EdgeInsets.all(16),
        children: [
          _TestMeter(
            spikes: _spikes,
            needed:
                settings.requiredShakes,
            fired: _fired,
          ),

          const SizedBox(height: 24),

          Text(
            'Sensitivity',
            style: Theme.of(context)
                .textTheme
                .titleMedium,
          ),

          Text(
            'Lower threshold = easier to trigger '
            '(but more false alarms). '
            'Test by shaking your phone above.',
            style: Theme.of(context)
                .textTheme
                .bodySmall,
          ),

          Slider(
            value:
                settings.thresholdG,
            min: 1.8,
            max: 3.6,
            divisions: 18,
            label: settings.thresholdG
                .toStringAsFixed(1),
            onChanged: (value) {
              save(
                settings.copyWith(
                  thresholdG:
                      value,
                ),
              );
            },
          ),

          const Row(
            mainAxisAlignment:
                MainAxisAlignment
                    .spaceBetween,
            children: [
              Text(
                'More sensitive',
              ),
              Text(
                'Firmer shake',
              ),
            ],
          ),

          const SizedBox(height: 16),

          Text(
            'Shakes required: ${settings.requiredShakes}',
            style: Theme.of(context)
                .textTheme
                .titleMedium,
          ),

          Slider(
            value: settings
                .requiredShakes
                .toDouble(),
            min: 2,
            max: 6,
            divisions: 4,
            label:
                '${settings.requiredShakes}',
            onChanged: (value) {
              save(
                settings.copyWith(
                  requiredShakes:
                      value.round(),
                ),
              );
            },
          ),

          const Divider(
            height: 32,
          ),

          Text(
            'When triggered',
            style: Theme.of(context)
                .textTheme
                .titleMedium,
          ),

          ListTile(
            contentPadding:
                EdgeInsets.zero,
            title: const Text(
              'Cancel countdown',
            ),
            subtitle: Text(
              '${settings.countdownSeconds} seconds to cancel a false alarm',
            ),
            trailing: SizedBox(
              width: 160,
              child: Slider(
                value: settings
                    .countdownSeconds
                    .toDouble(),
                min: 0,
                max: 15,
                divisions: 15,
                label:
                    '${settings.countdownSeconds}s',
                onChanged: (value) {
                  save(
                    settings.copyWith(
                      countdownSeconds:
                          value.round(),
                    ),
                  );
                },
              ),
            ),
          ),

          SwitchListTile(
            contentPadding:
                EdgeInsets.zero,
            title: const Text(
              'Stealth mode',
            ),
            subtitle: const Text(
              'Send instantly with no visible countdown — '
              'for when it isn\'t safe to show the screen.',
            ),
            value:
                settings.stealthMode,
            onChanged: (value) {
              save(
                settings.copyWith(
                  stealthMode:
                      value,
                ),
              );
            },
          ),

          const Divider(
            height: 32,
          ),

          Text(
            'During an emergency',
            style: Theme.of(context)
                .textTheme
                .titleMedium,
          ),

          SwitchListTile(
            contentPadding:
                EdgeInsets.zero,
            title: const Text(
              'Record audio evidence',
            ),
            subtitle: const Text(
              'Capture a short audio clip on SOS '
              'and attach it for guardians.',
            ),
            value: settings
                .captureAudioOnSos,
            onChanged: (value) {
              save(
                settings.copyWith(
                  captureAudioOnSos:
                      value,
                ),
              );
            },
          ),

          SwitchListTile(
            contentPadding:
                EdgeInsets.zero,
            title: const Text(
              'Siren + flashlight strobe',
            ),
            subtitle: const Text(
              'Draw attention on SOS. '
              'Ignored in stealth mode.',
            ),
            value:
                settings.sirenOnSos,
            onChanged: (value) {
              save(
                settings.copyWith(
                  sirenOnSos:
                      value,
                ),
              );
            },
          ),

          ListTile(
            contentPadding:
                EdgeInsets.zero,
            title: const Text(
              'Escalate if unanswered',
            ),
            subtitle: Text(
              'Notify the next contact after '
              '${settings.escalationMinutes} min '
              'with no response.',
            ),
            trailing: SizedBox(
              width: 160,
              child: Slider(
                value: settings
                    .escalationMinutes
                    .toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                label:
                    '${settings.escalationMinutes} min',
                onChanged: (value) {
                  save(
                    settings.copyWith(
                      escalationMinutes:
                          value.round(),
                    ),
                  );
                },
              ),
            ),
          ),

          const Divider(
            height: 32,
          ),

          Text(
            'Voice trigger',
            style: Theme.of(context)
                .textTheme
                .titleMedium,
          ),

          SwitchListTile(
            contentPadding:
                EdgeInsets.zero,
            title: const Text(
              'Say a wake word to trigger',
            ),
            subtitle: const Text(
              'Listens on-device for a wake word so you can '
              'trigger hands-free. Recognition happens entirely '
              'on your phone — no audio is recorded or sent. '
              'Uses the microphone and more battery.',
            ),
            value: settings
                .voiceTriggerEnabled,
            onChanged:
                (value) async {
              if (!value) {
                save(
                  settings.copyWith(
                    voiceTriggerEnabled:
                        false,
                  ),
                );

                return;
              }

              final confirmed =
                  await _confirmVoiceConsent();

              if (!mounted) {
                return;
              }

              if (confirmed) {
                save(
                  settings.copyWith(
                    voiceTriggerEnabled:
                        true,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Future<bool>
      _confirmVoiceConsent() async {
    final result =
        await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Turn on voice trigger?',
          ),
          content: const Text(
            'To listen for your wake word, the app keeps '
            'the microphone active and analyses sound on '
            'your device. No audio is stored or sent anywhere. '
            'You can turn this off at any time.\n\n'
            'This uses extra battery and needs microphone permission.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              child: const Text(
                'Enable',
              ),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }
}

class _TestMeter
    extends StatelessWidget {
  const _TestMeter({
    required this.spikes,
    required this.needed,
    required this.fired,
  });

  final int spikes;
  final int needed;
  final bool fired;

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      padding:
          const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: fired
            ? AppTheme
                .emergencyRed
                .withOpacity(0.12)
            : Theme.of(context)
                .colorScheme
                .surface,
        borderRadius:
            BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            fired
                ? 'Would trigger SOS ✓'
                : 'Test your shake',
            style: TextStyle(
              fontSize: 18,
              fontWeight:
                  FontWeight.w700,
              color: fired
                  ? AppTheme
                      .emergencyRed
                  : null,
            ),
          ),

          const SizedBox(height: 12),

          Row(
            mainAxisAlignment:
                MainAxisAlignment
                    .center,
            children:
                List.generate(
              needed,
              (index) {
                final active =
                    index < spikes;

                return Padding(
                  padding:
                      const EdgeInsets
                          .symmetric(
                    horizontal: 4,
                  ),
                  child: Icon(
                    active
                        ? Icons.circle
                        : Icons
                            .circle_outlined,
                    color: active
                        ? AppTheme
                            .emergencyRed
                        : Colors.grey,
                    size: 28,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}