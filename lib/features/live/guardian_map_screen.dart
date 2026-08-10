import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/ack.dart';
import '../../core/services/emergency_numbers.dart';
import '../../core/services/firestore_alert_gateway.dart';

/// In-app live map used by a guardian to watch a shared session.
///
/// Reads the same:
///
/// publicTracks/{trackId}
///
/// document that the guardian web page uses.
class GuardianMapScreen extends StatefulWidget {
  const GuardianMapScreen({
    super.key,
    required this.trackId,
  });

  /// SOS event id or live-session id.
  final String trackId;

  @override
  State<GuardianMapScreen> createState() =>
      _GuardianMapScreenState();
}

class _GuardianMapScreenState
    extends State<GuardianMapScreen> {
  GoogleMapController? _map;

  bool _acked = false;
  bool _sendingAck = false;

  Future<void> _acknowledge(
    AckResponse response,
  ) async {
    if (_sendingAck) {
      return;
    }

    setState(() {
      _sendingAck = true;
    });

    try {
      final uid =
          FirebaseAuth.instance.currentUser?.uid;

      var guardianName = 'A guardian';

      if (uid != null) {
        final userDocument =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(uid)
                .get();

        guardianName =
            userDocument.data()?['name']
                    as String? ??
                guardianName;
      }

      await FirestoreAlertGateway()
          .acknowledge(
        widget.trackId,
        Ack(
          id: '',
          guardianName: guardianName,
          response: response,
          at: DateTime.now(),
        ),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _acked = true;
      });

      if (response ==
          AckResponse.callingPolice) {
        final emergencyNumber =
            EmergencyNumbers
                .forDeviceLocale();

        final uri = Uri(
          scheme: 'tel',
          path: emergencyNumber,
        );

        if (await canLaunchUrl(uri)) {
          await launchUrl(
            uri,
            mode:
                LaunchMode.externalApplication,
          );
        }
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            'Could not send guardian response: $error',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _sendingAck = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    return StreamBuilder<
        DocumentSnapshot<
            Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('publicTracks')
          .doc(widget.trackId)
          .snapshots(),
      builder: (
        context,
        snapshot,
      ) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(
              title: const Text(
                'Guardian tracking',
              ),
            ),
            body: const Center(
              child: Text(
                'Could not load live location.',
              ),
            ),
          );
        }

        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(
              title: const Text(
                'Guardian tracking',
              ),
            ),
            body: const Center(
              child:
                  CircularProgressIndicator(),
            ),
          );
        }

        final data =
            snapshot.data?.data();

        if (data == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text(
                'Guardian tracking',
              ),
            ),
            body: const Center(
              child: Text(
                'This tracking session is unavailable.',
              ),
            ),
          );
        }

        final name =
            data['userName']
                    as String? ??
                'Someone';

        final status =
            data['status']
                    as String? ??
                'active';

        final kind =
            data['kind']
                    as String? ??
                'sos';

        final latitude =
            (data['lat'] as num?)
                ?.toDouble();

        final longitude =
            (data['lng'] as num?)
                ?.toDouble();

        final updatedAt =
            data['updatedAt'];

        final DateTime? updated =
            updatedAt is Timestamp
                ? updatedAt.toDate()
                : null;

        final active =
            status == 'active';

        final position =
            latitude != null &&
                    longitude != null
                ? LatLng(
                    latitude,
                    longitude,
                  )
                : null;

        if (position != null &&
            _map != null) {
          WidgetsBinding.instance
              .addPostFrameCallback(
            (_) {
              _map?.animateCamera(
                CameraUpdate.newLatLng(
                  position,
                ),
              );
            },
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              active
                  ? '$name — live'
                  : name,
            ),
            backgroundColor: active
                ? const Color(
                    0xFFE53935,
                  )
                : const Color(
                    0xFF2E7D32,
                  ),
            foregroundColor:
                Colors.white,
          ),

          body: position == null
              ? const Center(
                  child: Text(
                    'Waiting for location…',
                  ),
                )
              : Stack(
                  children: [
                    GoogleMap(
                      initialCameraPosition:
                          CameraPosition(
                        target:
                            position,
                        zoom: 16,
                      ),
                      onMapCreated:
                          (controller) {
                        _map =
                            controller;
                      },
                      myLocationEnabled:
                          true,
                      myLocationButtonEnabled:
                          true,
                      markers: {
                        Marker(
                          markerId:
                              const MarkerId(
                            'subject',
                          ),
                          position:
                              position,
                          infoWindow:
                              InfoWindow(
                            title: name,
                          ),
                        ),
                      },
                    ),

                    if (updated != null)
                      const Positioned(
                        left: 16,
                        top: 16,
                        child:
                            _UpdatedCardPlaceholder(),
                      ),

                    if (updated != null)
                      Positioned(
                        left: 16,
                        top: 16,
                        child: Card(
                          child: Padding(
                            padding:
                                const EdgeInsets
                                    .all(
                              10,
                            ),
                            child: Text(
                              'Updated ${TimeOfDay.fromDateTime(updated).format(context)}',
                            ),
                          ),
                        ),
                      ),

                    // Guardian response controls are shown
                    // only during an active emergency.
                    if (kind == 'sos' &&
                        active)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 16,
                        child: _acked
                            ? const Card(
                                color:
                                    Color(
                                  0xFF2E7D32,
                                ),
                                child:
                                    Padding(
                                  padding:
                                      EdgeInsets
                                          .all(
                                    14,
                                  ),
                                  child: Text(
                                    'Response sent — they can see help is coming.',
                                    style:
                                        TextStyle(
                                      color:
                                          Colors.white,
                                    ),
                                  ),
                                ),
                              )
                            : Row(
                                children: [
                                  Expanded(
                                    child:
                                        FilledButton
                                            .icon(
                                      onPressed:
                                          _sendingAck
                                              ? null
                                              : () {
                                                  _acknowledge(
                                                    AckResponse.onMyWay,
                                                  );
                                                },
                                      icon:
                                          const Icon(
                                        Icons
                                            .directions_run,
                                      ),
                                      label:
                                          const Text(
                                        "I'm on my way",
                                      ),
                                    ),
                                  ),

                                  const SizedBox(
                                    width: 8,
                                  ),

                                  Expanded(
                                    child:
                                        FilledButton
                                            .icon(
                                      style:
                                          FilledButton
                                              .styleFrom(
                                        backgroundColor:
                                            const Color(
                                          0xFFB71C1C,
                                        ),
                                      ),
                                      onPressed:
                                          _sendingAck
                                              ? null
                                              : () {
                                                  _acknowledge(
                                                    AckResponse.callingPolice,
                                                  );
                                                },
                                      icon:
                                          const Icon(
                                        Icons
                                            .local_police,
                                      ),
                                      label:
                                          const Text(
                                        'Call police',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

/// Kept const so the analyzer can optimize the static widget tree.
/// The real timestamp card is rendered immediately above it.
class _UpdatedCardPlaceholder
    extends StatelessWidget {
  const _UpdatedCardPlaceholder();

  @override
  Widget build(
    BuildContext context,
  ) {
    return const SizedBox.shrink();
  }
}