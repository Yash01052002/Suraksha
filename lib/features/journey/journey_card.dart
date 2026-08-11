import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import 'journey_controller.dart';

/// Home-screen card to start / monitor a "get me there safely" journey.
/// Hidden in dev mode where no [JourneyController] is provided.
class JourneyCard extends StatelessWidget {
  const JourneyCard({super.key});

  JourneyController? _controller(BuildContext context) {
    try {
      return Provider.of<JourneyController>(context);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller(context);

    if (controller == null) {
      return const SizedBox.shrink();
    }

    if (controller.isActive) {
      return _JourneyActive(
        controller: controller,
      );
    }

    return Card(
      child: ListTile(
        leading: const Icon(
          Icons.timer_outlined,
          color: Color(0xFF2E7D32),
        ),
        title: const Text(
          'Get me there safely',
        ),
        subtitle: const Text(
          "Auto-alert guardians if you don't arrive in time",
        ),
        trailing: const Icon(
          Icons.chevron_right,
        ),
        onTap: () => _pickEta(
          context,
          controller,
        ),
      ),
    );
  }

  Future<void> _pickEta(
    BuildContext context,
    JourneyController controller,
  ) async {
    const options = <String, Duration>{
      '15 minutes': Duration(minutes: 15),
      '30 minutes': Duration(minutes: 30),
      '1 hour': Duration(hours: 1),
      '2 hours': Duration(hours: 2),
    };

    final eta = await showModalBottomSheet<Duration>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'I should arrive within…',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final entry in options.entries)
                ListTile(
                  leading: const Icon(
                    Icons.schedule,
                  ),
                  title: Text(
                    entry.key,
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                  ),
                  onTap: () {
                    Navigator.pop(
                      ctx,
                      entry.value,
                    );
                  },
                ),
            ],
          ),
        );
      },
    );

    if (eta != null) {
      controller.start(
        eta: eta,
      );
    }
  }
}

// ============================================================
// ACTIVE JOURNEY
// ============================================================

class _JourneyActive extends StatefulWidget {
  const _JourneyActive({
    required this.controller,
  });

  final JourneyController controller;

  @override
  State<_JourneyActive> createState() =>
      _JourneyActiveState();
}

class _JourneyActiveState extends State<_JourneyActive> {
  Timer? _uiTicker;

  @override
  void initState() {
    super.initState();

    // Force the visible countdown to refresh every second.
    _uiTicker = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (!mounted) {
          return;
        }

        setState(() {});
      },
    );
  }

  @override
  void dispose() {
    _uiTicker?.cancel();
    super.dispose();
  }

  String _fmt(Duration duration) {
    if (duration.isNegative) {
      return '00:00';
    }

    final hours = duration.inHours;

    final minutes = duration.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');

    final seconds = duration.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '$minutes:$seconds';
    }

    return '$minutes:$seconds';
  }

  Color _timerColor(
    Duration remaining,
    bool prompt,
  ) {
    if (prompt ||
        remaining.inSeconds <= 60) {
      return const Color(0xFFFF4D6D);
    }

    if (remaining.inMinutes < 5) {
      return const Color(0xFFFFB74D);
    }

    return Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final journey = controller.journey;

    // The controller may remove the journey when it becomes overdue.
    // The parent normally rebuilds immediately, but this guard also
    // protects the local one-second UI ticker.
    if (journey == null) {
      return const SizedBox.shrink();
    }

    final remaining = journey.remaining;
    final prompt = controller.needsCheckIn;

    final accentColor = prompt
        ? AppTheme.emergencyRed
        : const Color(0xFF26D980);

    final timerColor = _timerColor(
      remaining,
      prompt,
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: prompt
              ? const [
                  Color(0xFF461A25),
                  Color(0xFF241625),
                ]
              : const [
                  Color(0xFF123F46),
                  Color(0xFF142C46),
                ],
        ),
        border: Border.all(
          color: accentColor.withOpacity(0.40),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            // --------------------------------------------------
            // HEADER
            // --------------------------------------------------

            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accentColor
                        .withOpacity(0.15),
                    borderRadius:
                        BorderRadius.circular(14),
                  ),
                  child: Icon(
                    prompt
                        ? Icons.warning_amber_rounded
                        : Icons.timer_rounded,
                    color: accentColor,
                    size: 27,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        prompt
                            ? 'Almost due — are you safe?'
                            : 'Journey in progress',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight:
                              FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        prompt
                            ? 'Confirm your safety before the timer ends'
                            : 'SOS will trigger if you do not arrive in time',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            // --------------------------------------------------
            // LARGE LIVE COUNTDOWN
            // --------------------------------------------------

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 15,
              ),
              decoration: BoxDecoration(
                color:
                    Colors.black.withOpacity(0.18),
                borderRadius:
                    BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Text(
                    prompt
                        ? 'CHECK IN NOW'
                        : 'TIME UNTIL CHECK-IN',
                    style: TextStyle(
                      color: prompt
                          ? const Color(
                              0xFFFF8A9E,
                            )
                          : Colors.white60,
                      fontSize: 11,
                      fontWeight:
                          FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),

                  const SizedBox(height: 7),

                  Text(
                    _fmt(remaining),
                    style: TextStyle(
                      color: timerColor,
                      fontSize: 32,
                      fontWeight:
                          FontWeight.w900,
                      letterSpacing: 1.5,
                      fontFeatures: const [
                        FontFeature
                            .tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // --------------------------------------------------
            // ACTIONS
            // --------------------------------------------------

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style:
                        OutlinedButton.styleFrom(
                      foregroundColor:
                          const Color(
                        0xFFFF4D6D,
                      ),
                      side: const BorderSide(
                        color: Color(
                          0xFFFF4D6D,
                        ),
                        width: 1.5,
                      ),
                      padding:
                          const EdgeInsets.symmetric(
                        vertical: 14,
                      ),
                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(
                          16,
                        ),
                      ),
                    ),
                    icon: const Icon(
                      Icons.add_alarm_rounded,
                    ),
                    label: const Text(
                      '+15 min',
                      style: TextStyle(
                        fontWeight:
                            FontWeight.w700,
                      ),
                    ),
                    onPressed: () {
                      controller.extend(
                        const Duration(
                          minutes: 15,
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: FilledButton.icon(
                    style:
                        FilledButton.styleFrom(
                      backgroundColor:
                          AppTheme.safeGreen,
                      foregroundColor:
                          Colors.white,
                      padding:
                          const EdgeInsets.symmetric(
                        vertical: 14,
                      ),
                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(
                          16,
                        ),
                      ),
                    ),
                    icon: const Icon(
                      Icons.check_rounded,
                    ),
                    label: const Text(
                      "I've arrived",
                      style: TextStyle(
                        fontWeight:
                            FontWeight.w700,
                      ),
                    ),
                    onPressed:
                        controller.arriveSafely,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}