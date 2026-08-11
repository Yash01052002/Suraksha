import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/live_session.dart';
import 'guardian_map_screen.dart';
import 'live_share_controller.dart';

/// Home-screen card to start/stop a proactive live-location share.
/// Hidden in dev mode where no [LiveShareController] is provided.
class LiveShareCard extends StatelessWidget {
  const LiveShareCard({super.key});

  LiveShareController? _controller(BuildContext context) {
    try {
      return Provider.of<LiveShareController>(context);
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

    if (controller.isSharing) {
      return _SharingActive(
        controller: controller,
      );
    }

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _pickDuration(
          context,
          controller,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 18,
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF2E7D32)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.share_location_rounded,
                  color: Color(0xFF2E7D32),
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Share live location',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Let a guardian follow your trip',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDuration(
    BuildContext context,
    LiveShareController controller,
  ) async {
    final choice =
        await showModalBottomSheet<ShareDuration>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(
              bottom: 12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    12,
                  ),
                  child: Text(
                    'Share for how long?',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (final duration
                    in ShareDuration.values)
                  ListTile(
                    leading: const Icon(
                      Icons.timer_outlined,
                    ),
                    title: Text(
                      duration.label,
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                    ),
                    onTap: () {
                      Navigator.pop(
                        ctx,
                        duration,
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (choice != null) {
      await controller.start(choice);
    }
  }
}

class _SharingActive extends StatelessWidget {
  const _SharingActive({
    required this.controller,
  });

  final LiveShareController controller;

  @override
  Widget build(BuildContext context) {
    final session = controller.session!;
    final remaining = session.remaining;

    final remainingText =
        _formatRemaining(remaining);

    final timerColor =
        _timerColor(remaining);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF123F46),
            Color(0xFF142C46),
          ],
        ),
        border: Border.all(
          color: const Color(0xFF26D980)
              .withOpacity(0.35),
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
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF26D980)
                        .withOpacity(0.15),
                    borderRadius:
                        BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.share_location_rounded,
                    color: Color(0xFF26D980),
                    size: 27,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sharing live location',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight:
                              FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Guardian can follow your location',
                        style: TextStyle(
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
                  decoration: const BoxDecoration(
                    color: Color(0xFF26D980),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 15,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.18),
                borderRadius:
                    BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  const Text(
                    'TIME REMAINING',
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    remainingText,
                    style: TextStyle(
                      color: timerColor,
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style:
                        OutlinedButton.styleFrom(
                      foregroundColor:
                          const Color(0xFFFF4D6D),
                      side: const BorderSide(
                        color: Color(0xFFFF4D6D),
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
                      Icons.map_rounded,
                    ),
                    label: const Text(
                      'Preview',
                      style: TextStyle(
                        fontWeight:
                            FontWeight.w700,
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              GuardianMapScreen(
                            trackId:
                                session.id,
                          ),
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
                          const Color(0xFFFF3458),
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
                      Icons.stop_rounded,
                    ),
                    label: const Text(
                      'Stop',
                      style: TextStyle(
                        fontWeight:
                            FontWeight.w700,
                      ),
                    ),
                    onPressed: controller.stop,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatRemaining(
    Duration? remaining,
  ) {
    if (remaining == null) {
      return '--:--';
    }

    if (remaining.isNegative) {
      return '00:00';
    }

    final hours = remaining.inHours;

    final minutes =
        remaining.inMinutes.remainder(60);

    final seconds =
        remaining.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  Color _timerColor(
    Duration? remaining,
  ) {
    if (remaining == null) {
      return Colors.white;
    }

    if (remaining.inMinutes < 1) {
      return const Color(0xFFFF4D6D);
    }

    if (remaining.inMinutes < 5) {
      return const Color(0xFFFFB74D);
    }

    return Colors.white;
  }
}