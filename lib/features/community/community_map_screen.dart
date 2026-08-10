import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/repositories/safety_report_repository.dart';
import '../../core/services/location_service.dart';
import 'report_sheet.dart';

/// Community safety map:
/// - shows pseudonymous nearby safety reports
/// - displays safe/caution areas
/// - allows the user to report the area currently at the map centre
class CommunityMapScreen extends StatefulWidget {
  const CommunityMapScreen({
    super.key,
    required this.repo,
  });

  final SafetyReportRepository repo;

  @override
  State<CommunityMapScreen> createState() =>
      _CommunityMapScreenState();
}

class _CommunityMapScreenState
    extends State<CommunityMapScreen> {
  final LocationService _location = LocationService();

  GoogleMapController? _map;

  /// India centroid fallback until GPS is available.
  LatLng _center = const LatLng(
    20.5937,
    78.9629,
  );

  bool _loading = true;

  Set<Circle> _circles = <Circle>{};
  Set<Marker> _markers = <Marker>{};

  @override
  void initState() {
    super.initState();
    _init();
  }

  /// Load the user's current location and nearby reports.
  Future<void> _init() async {
    try {
      final hasPermission =
          await _location.ensurePermission();

      if (hasPermission) {
        final pos =
            await _location.currentFix();

        if (pos != null) {
          _center = LatLng(
            pos.latitude,
            pos.longitude,
          );
        }
      }

      await _reload();
    } catch (e) {
      debugPrint(
        'Community map initialization failed: $e',
      );
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _loading = false;
    });

    await _map?.animateCamera(
      CameraUpdate.newLatLngZoom(
        _center,
        15,
      ),
    );
  }

  /// Reload reports around the current map centre.
  Future<void> _reload() async {
    try {
      final reports =
          await widget.repo.nearby(
        lat: _center.latitude,
        lng: _center.longitude,
        radiusKm: 3,
      );

      final circles = <Circle>{};
      final markers = <Marker>{};

      for (final report in reports) {
        final color =
            report.category.isPositive
                ? Colors.green
                : Colors.redAccent;

        final position = LatLng(
          report.lat,
          report.lng,
        );

        circles.add(
          Circle(
            circleId:
                CircleId(report.id),
            center: position,
            radius: 60,
            fillColor:
                color.withOpacity(0.25),
            strokeColor:
                color.withOpacity(0.6),
            strokeWidth: 1,
          ),
        );

        markers.add(
          Marker(
            markerId:
                MarkerId(report.id),
            position: position,
            icon: BitmapDescriptor
                .defaultMarkerWithHue(
              report.category.isPositive
                  ? BitmapDescriptor
                      .hueGreen
                  : BitmapDescriptor
                      .hueRed,
            ),
            infoWindow: InfoWindow(
              title:
                  report.category.label,
              snippet: report.note,
            ),
          ),
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _circles = circles;
        _markers = markers;
      });
    } catch (e) {
      debugPrint(
        'Could not load community reports: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Could not load safety reports.',
          ),
        ),
      );
    }
  }

  /// Open the report sheet and save a new area report.
  Future<void> _report() async {
    final result =
        await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          const ReportSheet(),
    );

    if (result == null ||
        !mounted) {
      return;
    }

    try {
      await widget.repo.add(
        lat: _center.latitude,
        lng: _center.longitude,
        category: result.category,
        note: result.note,
      );

      await _reload();

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Thanks — your report helps others.',
          ),
        ),
      );
    } catch (e) {
      debugPrint(
        'Could not submit safety report: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Could not submit your report.',
          ),
        ),
      );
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
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Community safety',
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.refresh,
            ),
            tooltip:
                'Reload this area',
            onPressed: _reload,
          ),
        ],
      ),

      floatingActionButton:
          FloatingActionButton.extended(
        onPressed: _report,
        icon: const Icon(
          Icons.add_location_alt,
        ),
        label:
            const Text('Report area'),
      ),

      body: _loading
          ? const Center(
              child:
                  CircularProgressIndicator(),
            )
          : Stack(
              children: [
                GoogleMap(
                  initialCameraPosition:
                      CameraPosition(
                    target: _center,
                    zoom: 15,
                  ),
                  onMapCreated:
                      (controller) {
                    _map = controller;
                  },
                  myLocationEnabled: true,
                  myLocationButtonEnabled:
                      true,
                  circles: _circles,
                  markers: _markers,
                  onCameraMove:
                      (position) {
                    _center =
                        position.target;
                  },
                ),

                // Centre crosshair showing
                // where a new report will be placed.
                const IgnorePointer(
                  child: Center(
                    child: Icon(
                      Icons.add,
                      size: 36,
                      color:
                          Colors.black54,
                    ),
                  ),
                ),

                const Positioned(
                  left: 12,
                  bottom: 12,
                  child: _Legend(),
                ),
              ],
            ),
    );
  }
}

class _Legend
    extends StatelessWidget {
  const _Legend();

  @override
  Widget build(
    BuildContext context,
  ) {
    return const Card(
      child: Padding(
        padding:
            EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),
        child: Row(
          mainAxisSize:
              MainAxisSize.min,
          children: [
            Icon(
              Icons.circle,
              color: Colors.green,
              size: 12,
            ),
            SizedBox(width: 4),
            Text('Safe'),
            SizedBox(width: 12),
            Icon(
              Icons.circle,
              color:
                  Colors.redAccent,
              size: 12,
            ),
            SizedBox(width: 4),
            Text('Caution'),
          ],
        ),
      ),
    );
  }
}