import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/ack.dart';
import '../../core/services/emergency_numbers.dart';
import '../../core/services/firestore_alert_gateway.dart';
import '../../core/theme/app_theme.dart';

class GuardianMapScreen extends StatefulWidget {
  const GuardianMapScreen({super.key, required this.trackId});
  final String trackId;

  @override
  State<GuardianMapScreen> createState() => _GuardianMapScreenState();
}

class _GuardianMapScreenState extends State<GuardianMapScreen> {
  final MapController _mapController = MapController();
  bool _mapReady = false;
  bool _acked = false;
  bool _sendingAck = false;
  LatLng? _lastPosition;

  Future<void> _acknowledge(AckResponse response) async {
    if (_sendingAck) return;
    setState(() => _sendingAck = true);

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      var guardianName = 'A guardian';

      if (uid != null) {
        final userDocument = await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .get();
        guardianName =
            userDocument.data()?['name'] as String? ?? guardianName;
      }

      await FirestoreAlertGateway().acknowledge(
        widget.trackId,
        Ack(
          id: '',
          guardianName: guardianName,
          response: response,
          at: DateTime.now(),
        ),
      );

      if (!mounted) return;
      setState(() => _acked = true);

      if (response == AckResponse.callingPolice) {
        final emergencyNumber = EmergencyNumbers.forDeviceLocale();
        final uri = Uri(scheme: 'tel', path: emergencyNumber);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not send guardian response: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _sendingAck = false);
    }
  }

  void _moveToPosition(LatLng position) {
    _lastPosition = position;
    if (!_mapReady) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mapReady) return;
      _mapController.move(position, 16);
    });
  }

  void _recenter() {
    final position = _lastPosition;
    if (position == null || !_mapReady) return;
    _mapController.move(position, 16);
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('publicTracks')
          .doc(widget.trackId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _StatusScaffold(
            icon: Icons.cloud_off_rounded,
            title: 'Tracking unavailable',
            message: 'Could not load the live tracking session.',
          );
        }

        if (!snapshot.hasData) {
          return const Scaffold(
            backgroundColor: AppTheme.background,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final data = snapshot.data?.data();

        if (data == null) {
          return const _StatusScaffold(
            icon: Icons.link_off_rounded,
            title: 'Session unavailable',
            message: 'This live tracking link is no longer available.',
          );
        }

        final name = data['userName'] as String? ?? 'Someone';
        final status = data['status'] as String? ?? 'active';
        final kind = data['kind'] as String? ?? 'sos';
        final latitude = (data['lat'] as num?)?.toDouble();
        final longitude = (data['lng'] as num?)?.toDouble();
        final updatedAt = data['updatedAt'];
        final updated =
            updatedAt is Timestamp ? updatedAt.toDate() : null;
        final active = status == 'active';

        final position = latitude != null && longitude != null
            ? LatLng(latitude, longitude)
            : null;

        if (position != null) {
          final changed = _lastPosition == null ||
              _lastPosition!.latitude != position.latitude ||
              _lastPosition!.longitude != position.longitude;
          if (changed) _moveToPosition(position);
        }

        return Scaffold(
          backgroundColor: AppTheme.background,
          appBar: AppBar(
            titleSpacing: 16,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  kind == 'sos'
                      ? 'Guardian emergency tracking'
                      : 'Live location sharing',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: position == null ? null : _recenter,
                icon: const Icon(Icons.my_location_rounded),
              ),
            ],
          ),
          body: position == null
              ? _WaitingForLocation(name: name, active: active)
              : Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: position,
                        initialZoom: 16,
                        minZoom: 3,
                        maxZoom: 19,
                        onMapReady: () {
                          _mapReady = true;
                          final target = _lastPosition ?? position;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && _mapReady) {
                              _mapController.move(target, 16);
                            }
                          });
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'app.suraksha',
                          maxNativeZoom: 19,
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: position,
                              width: 82,
                              height: 92,
                              alignment: Alignment.topCenter,
                              child: _SubjectMarker(
                                name: name,
                                active: active,
                              ),
                            ),
                          ],
                        ),
                        const RichAttributionWidget(
                          attributions: [
                            TextSourceAttribution(
                              'OpenStreetMap contributors',
                            ),
                          ],
                        ),
                      ],
                    ),
                    Positioned(
                      left: 14,
                      top: 14,
                      child: _LiveStatusPill(
                        active: active,
                        kind: kind,
                      ),
                    ),
                    if (updated != null)
                      Positioned(
                        right: 14,
                        top: 14,
                        child: _UpdatedPill(updated: updated),
                      ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: _GuardianPanel(
                        name: name,
                        active: active,
                        kind: kind,
                        acked: _acked,
                        sendingAck: _sendingAck,
                        onMyWay: () =>
                            _acknowledge(AckResponse.onMyWay),
                        onCallPolice: () =>
                            _acknowledge(AckResponse.callingPolice),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _GuardianPanel extends StatelessWidget {
  const _GuardianPanel({
    required this.name,
    required this.active,
    required this.kind,
    required this.acked,
    required this.sendingAck,
    required this.onMyWay,
    required this.onCallPolice,
  });

  final String name;
  final bool active;
  final String kind;
  final bool acked;
  final bool sendingAck;
  final VoidCallback onMyWay;
  final VoidCallback onCallPolice;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated.withOpacity(0.97),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: active
              ? AppTheme.brandPink.withOpacity(0.28)
              : AppTheme.safeGreen.withOpacity(0.28),
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                active
                    ? Icons.location_searching_rounded
                    : Icons.check_circle_rounded,
                color: active
                    ? AppTheme.emergencyRed
                    : AppTheme.safeGreen,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  active ? 'Tracking $name' : '$name is safe',
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (kind == 'sos' && active) ...[
            const SizedBox(height: 16),
            if (acked)
              const Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppTheme.safeGreen,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Response sent — they can see help is coming.',
                      style: TextStyle(color: AppTheme.textPrimary),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: sendingAck ? null : onMyWay,
                      icon: const Icon(Icons.directions_run_rounded),
                      label: const Text("I'm on my way"),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.emergencyRedDark,
                      ),
                      onPressed: sendingAck ? null : onCallPolice,
                      icon: const Icon(Icons.local_police_rounded),
                      label: const Text('Call police'),
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _LiveStatusPill extends StatelessWidget {
  const _LiveStatusPill({
    required this.active,
    required this.kind,
  });

  final bool active;
  final String kind;

  @override
  Widget build(BuildContext context) {
    final color =
        active ? AppTheme.emergencyRed : AppTheme.safeGreen;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated.withOpacity(0.95),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        active
            ? kind == 'sos'
                ? '● LIVE SOS'
                : '● LIVE SHARE'
            : '● SESSION ENDED',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _UpdatedPill extends StatelessWidget {
  const _UpdatedPill({required this.updated});
  final DateTime updated;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated.withOpacity(0.95),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        TimeOfDay.fromDateTime(updated).format(context),
        style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _WaitingForLocation extends StatelessWidget {
  const _WaitingForLocation({
    required this.name,
    required this.active,
  });

  final String name;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        active ? 'Waiting for $name’s location…' : 'Location unavailable',
        style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 16,
        ),
      ),
    );
  }
}

class _SubjectMarker extends StatelessWidget {
  const _SubjectMarker({
    required this.name,
    required this.active,
  });

  final String name;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color =
        active ? AppTheme.emergencyRed : AppTheme.safeGreen;

    return Tooltip(
      message: name,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Icon(
              Icons.person_pin_circle_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          Icon(
            Icons.arrow_drop_down_rounded,
            color: color,
            size: 30,
          ),
        ],
      ),
    );
  }
}

class _StatusScaffold extends StatelessWidget {
  const _StatusScaffold({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Guardian Tracking'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 58, color: AppTheme.textMuted),
              const SizedBox(height: 18),
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
