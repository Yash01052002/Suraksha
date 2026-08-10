import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class SosHistoryScreen extends StatelessWidget {
  const SosHistoryScreen({
    super.key,
    required this.userId,
  });

  final String userId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'SOS History',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('sosEvents')
            .where('userId', isEqualTo: userId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 56,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Could not load SOS history',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final docs = snapshot.data?.docs.toList() ?? [];

          // Sort locally so Firestore does not require a composite index.
          docs.sort((a, b) {
            final aDate = _dateFrom(a.data()['startedAt']);
            final bDate = _dateFrom(b.data()['startedAt']);

            if (aDate == null && bDate == null) {
              return 0;
            }

            if (aDate == null) {
              return 1;
            }

            if (bDate == null) {
              return -1;
            }

            return bDate.compareTo(aDate);
          });

          if (docs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history,
                      size: 72,
                    ),
                    SizedBox(height: 18),
                    Text(
                      'No SOS history yet',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Previous emergency events will appear here.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final document = docs[index];
              final data = document.data();

              final trigger =
                  data['trigger']?.toString() ?? 'manual';

              final status =
                  data['status']?.toString() ?? 'unknown';

              final startedAt =
                  _dateFrom(data['startedAt']);

              final lat = data['lat'];
              final lng = data['lng'];

              final battery =
                  data['batteryPct'];

              final isShake =
                  trigger.toLowerCase().contains('shake');

              final isResolved =
                  status.toLowerCase() == 'resolved';

              return Card(
                child: InkWell(
                  borderRadius:
                      BorderRadius.circular(12),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            SosHistoryDetailScreen(
                          eventId: document.id,
                          data: data,
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding:
                        const EdgeInsets.all(4),
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Icon(
                          isShake
                              ? Icons.vibration
                              : Icons.sos,
                        ),
                      ),
                      title: Text(
                        isShake
                            ? 'Shake SOS'
                            : 'Manual SOS',
                        style: const TextStyle(
                          fontWeight:
                              FontWeight.w700,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),

                          if (startedAt != null)
                            Text(
                              _formatDate(
                                startedAt,
                              ),
                            ),

                          if (lat != null &&
                              lng != null)
                            Text(
                              'Location: $lat, $lng',
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                            ),

                          if (battery != null)
                            Text(
                              'Battery: $battery%',
                            ),
                        ],
                      ),
                      trailing: Column(
                        mainAxisAlignment:
                            MainAxisAlignment.center,
                        children: [
                          Icon(
                            isResolved
                                ? Icons.check_circle
                                : Icons
                                    .warning_rounded,
                            color: isResolved
                                ? Colors.green
                                : Colors.orange,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            status.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight:
                                  FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  static DateTime? _dateFrom(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      return DateTime.tryParse(value);
    }

    return null;
  }

  static String _formatDate(DateTime date) {
    final day =
        date.day.toString().padLeft(2, '0');

    final month =
        date.month.toString().padLeft(2, '0');

    final hour =
        date.hour.toString().padLeft(2, '0');

    final minute =
        date.minute.toString().padLeft(2, '0');

    return '$day/$month/${date.year}  $hour:$minute';
  }
}

class SosHistoryDetailScreen
    extends StatelessWidget {
  const SosHistoryDetailScreen({
    super.key,
    required this.eventId,
    required this.data,
  });

  final String eventId;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final trigger =
        data['trigger']?.toString() ?? 'unknown';

    final status =
        data['status']?.toString() ?? 'unknown';

    final startedAt =
        SosHistoryScreen._dateFrom(
      data['startedAt'],
    );

    final lat = data['lat'];
    final lng = data['lng'];

    final battery =
        data['batteryPct'];

    final recipients =
        data['recipients'];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'SOS Details',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 8),

          const CircleAvatar(
            radius: 42,
            child: Icon(
              Icons.warning_rounded,
              size: 46,
            ),
          ),

          const SizedBox(height: 18),

          Text(
            trigger.toLowerCase().contains('shake')
                ? 'Shake SOS'
                : 'Manual SOS',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(
                  fontWeight:
                      FontWeight.bold,
                ),
          ),

          const SizedBox(height: 24),

          _HistoryDetailCard(
            icon: Icons.info_outline,
            title: 'Status',
            value: status.toUpperCase(),
          ),

          _HistoryDetailCard(
            icon:
                Icons.notifications_active_outlined,
            title: 'Trigger',
            value: trigger,
          ),

          if (startedAt != null)
            _HistoryDetailCard(
              icon: Icons.schedule,
              title: 'Started',
              value:
                  SosHistoryScreen._formatDate(
                startedAt,
              ),
            ),

          if (lat != null && lng != null)
            _HistoryDetailCard(
              icon:
                  Icons.location_on_outlined,
              title: 'Location',
              value: '$lat, $lng',
            ),

          if (lat != null && lng != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    final latitude = lat is num
                        ? lat.toDouble()
                        : double.tryParse(lat.toString());
                    final longitude = lng is num
                        ? lng.toDouble()
                        : double.tryParse(lng.toString());

                    if (latitude == null || longitude == null) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Invalid location coordinates.'),
                          ),
                        );
                      }
                      return;
                    }

                    final uri = Uri.parse(
                      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
                    );

                    final opened = await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    );

                    if (!opened && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not open Google Maps.'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Open Location in Google Maps'),
                ),
              ),
            ),

          if (battery != null)
            _HistoryDetailCard(
              icon: Icons.battery_full,
              title: 'Battery',
              value: '$battery%',
            ),

          if (recipients is List)
            _HistoryDetailCard(
              icon: Icons.people_outline,
              title: 'Recipients',
              value:
                  '${recipients.length} contact(s)',
            ),

          _HistoryDetailCard(
            icon: Icons.fingerprint,
            title: 'Event ID',
            value: eventId,
          ),
        ],
      ),
    );
  }
}

class _HistoryDetailCard
    extends StatelessWidget {
  const _HistoryDetailCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin:
          const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          child: Icon(icon),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(value),
      ),
    );
  }
}