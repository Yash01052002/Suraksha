import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/repositories/safety_report_repository.dart';
import '../../core/services/location_service.dart';
import 'report_sheet.dart';

/// Community safety map:
/// - shows pseudonymous nearby safety reports
/// - displays safe/caution areas
/// - allows the user to report the area currently at the map centre
/// - handles map tile failures gracefully
/// - lets the user retry failed map tiles
/// - lets the user search reports after moving to another area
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
  final LocationService _location =
      LocationService();

  final MapController _mapController =
      MapController();

  /// India centroid fallback until GPS is available.
  LatLng _center = const LatLng(
    20.5937,
    78.9629,
  );

  bool _loading = true;
  bool _mapReady = false;

  bool _reportsLoading = false;

  bool _tileError = false;

  bool _areaMoved = false;

  int _tileLayerGeneration = 0;

  List<CircleMarker> _circles = const [];
  List<Marker> _markers = const [];

  @override
  void initState() {
    super.initState();

    _init();
  }

  // ============================================================
  // INITIALIZATION
  // ============================================================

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

      await _reload(
        showErrorMessage: false,
      );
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

    if (_mapReady) {
      _mapController.move(
        _center,
        15,
      );
    }
  }

  // ============================================================
  // COMMUNITY REPORTS
  // ============================================================

  /// Reload reports around the current map centre.
  Future<void> _reload({
    bool showErrorMessage = true,
  }) async {
    if (_reportsLoading) {
      return;
    }

    if (mounted) {
      setState(() {
        _reportsLoading = true;
      });
    }

    try {
      final reports =
          await widget.repo.nearby(
        lat: _center.latitude,
        lng: _center.longitude,
        radiusKm: 3,
      );

      final circles =
          <CircleMarker>[];

      final markers =
          <Marker>[];

      for (final report in reports) {
        final color =
            report.category.isPositive
                ? Colors.green
                : Colors.redAccent;

        final position = LatLng(
          report.lat,
          report.lng,
        );

        // ------------------------------------------------------
        // SAFETY AREA CIRCLE
        // ------------------------------------------------------

        circles.add(
          CircleMarker(
            point: position,
            radius: 60,
            useRadiusInMeter: true,
            color:
                color.withOpacity(0.22),
            borderColor:
                color.withOpacity(0.75),
            borderStrokeWidth: 1.5,
          ),
        );

        // ------------------------------------------------------
        // SAFETY REPORT MARKER
        // ------------------------------------------------------

        markers.add(
          Marker(
            point: position,
            width: 46,
            height: 46,
            child: GestureDetector(
              onTap: () {
                if (!mounted) {
                  return;
                }

                _showReportDetails(
                  report: report,
                  color: color,
                );
              },
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  border: Border.all(
                    color: Colors.white,
                    width: 3,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color:
                          Colors.black26,
                      blurRadius: 8,
                      offset:
                          Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  report.category
                          .isPositive
                      ? Icons
                          .shield_rounded
                      : Icons
                          .warning_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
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

        _reportsLoading = false;
        _areaMoved = false;
      });
    } catch (e) {
      debugPrint(
        'Could not load community reports: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _reportsLoading = false;
      });

      if (showErrorMessage) {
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
  }

  // ============================================================
  // REPORT DETAILS
  // ============================================================

  void _showReportDetails({
    required dynamic report,
    required Color color,
  }) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(
              20,
              8,
              20,
              24,
            ),
            child: Column(
              mainAxisSize:
                  MainAxisSize.min,
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      report.category
                              .isPositive
                          ? Icons
                              .verified_user_rounded
                          : Icons
                              .warning_amber_rounded,
                      color: color,
                    ),

                    const SizedBox(
                      width: 10,
                    ),

                    Expanded(
                      child: Text(
                        report.category
                            .label,
                        style:
                            Theme.of(ctx)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight:
                                      FontWeight
                                          .w800,
                                ),
                      ),
                    ),
                  ],
                ),

                if (report.note
                        ?.trim()
                        .isNotEmpty ??
                    false) ...[
                  const SizedBox(
                    height: 14,
                  ),
                  Text(
                    report.note ?? '',
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // SUBMIT REPORT
  // ============================================================

  /// Open the report sheet and save a new area report.
  Future<void> _report() async {
    final result =
        await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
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

      await _reload(
        showErrorMessage: false,
      );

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

  // ============================================================
  // CURRENT LOCATION
  // ============================================================

  /// Move the map back to the user's current GPS location.
  Future<void> _goToMyLocation() async {
    try {
      final hasPermission =
          await _location.ensurePermission();

      if (!hasPermission) {
        return;
      }

      final pos =
          await _location.currentFix();

      if (pos == null ||
          !mounted) {
        return;
      }

      final point = LatLng(
        pos.latitude,
        pos.longitude,
      );

      setState(() {
        _center = point;
        _areaMoved = false;
      });

      if (_mapReady) {
        _mapController.move(
          point,
          16,
        );
      }

      await _reload();
    } catch (e) {
      debugPrint(
        'Could not move to current location: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Could not get your current location.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // MAP TILE ERROR / RETRY
  // ============================================================

  void _onTileError(
    Object error,
  ) {
    debugPrint(
      'OpenStreetMap tile error: $error',
    );

    if (!mounted ||
        _tileError) {
      return;
    }

    WidgetsBinding.instance
        .addPostFrameCallback(
      (_) {
        if (!mounted ||
            _tileError) {
          return;
        }

        setState(() {
          _tileError = true;
        });
      },
    );
  }

  void _retryMapTiles() {
    setState(() {
      _tileError = false;

      // Giving TileLayer a new key forces a fresh tile-layer
      // instance instead of leaving the failed one on screen.
      _tileLayerGeneration++;
    });

    if (_mapReady) {
      WidgetsBinding.instance
          .addPostFrameCallback(
        (_) {
          if (!mounted) {
            return;
          }

          _mapController.move(
            _center,
            _mapController.camera.zoom,
          );
        },
      );
    }
  }

  // ============================================================
  // MOVED MAP AREA
  // ============================================================

  Future<void> _searchThisArea() async {
    await _reload();
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _mapController.dispose();

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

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
              Icons.my_location_rounded,
            ),
            tooltip: 'My location',
            onPressed:
                _goToMyLocation,
          ),

          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
            ),
            tooltip:
                'Reload this area',
            onPressed:
                _reportsLoading
                    ? null
                    : () {
                        _reload();
                      },
          ),
        ],
      ),

      floatingActionButton:
          FloatingActionButton.extended(
        onPressed: _report,
        icon: const Icon(
          Icons.add_location_alt_rounded,
        ),
        label: const Text(
          'Report area',
        ),
      ),

      body: _loading
          ? const Center(
              child:
                  CircularProgressIndicator(),
            )
          : Stack(
              children: [
                // ==================================================
                // MAP
                // ==================================================

                Positioned.fill(
                  child: ColoredBox(
                    color: const Color(
                      0xFFE9E6DF,
                    ),
                    child: FlutterMap(
                      mapController:
                          _mapController,
                      options: MapOptions(
                        initialCenter:
                            _center,
                        initialZoom: 15,
                        minZoom: 3,
                        maxZoom: 19,

                        onMapReady: () {
                          _mapReady =
                              true;

                          WidgetsBinding
                              .instance
                              .addPostFrameCallback(
                            (_) {
                              if (!mounted) {
                                return;
                              }

                              _mapController
                                  .move(
                                _center,
                                15,
                              );
                            },
                          );
                        },

                        onPositionChanged: (
                          camera,
                          hasGesture,
                        ) {
                          _center =
                              camera.center;

                          if (hasGesture &&
                              !_areaMoved &&
                              mounted) {
                            setState(() {
                              _areaMoved =
                                  true;
                            });
                          }
                        },
                      ),

                      children: [
                        // ------------------------------------------
                        // OPENSTREETMAP TILES
                        // ------------------------------------------

                        TileLayer(
                          key: ValueKey(
                            'osm-tiles-$_tileLayerGeneration',
                          ),

                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',

                          // Use the actual package/application
                          // identifier instead of a generic UA.
                          userAgentPackageName:
                              'com.example.suraksha',

                          maxNativeZoom:
                              19,

                          errorTileCallback: (
                            tile,
                            error,
                            stackTrace,
                          ) {
                            _onTileError(
                              error,
                            );
                          },
                        ),

                        // ------------------------------------------
                        // COMMUNITY SAFETY AREAS
                        // ------------------------------------------

                        CircleLayer(
                          circles:
                              _circles,
                        ),

                        // ------------------------------------------
                        // COMMUNITY REPORT MARKERS
                        // ------------------------------------------

                        MarkerLayer(
                          markers:
                              _markers,
                        ),

                        // ------------------------------------------
                        // OPENSTREETMAP ATTRIBUTION
                        // ------------------------------------------

                        const RichAttributionWidget(
                          attributions: [
                            TextSourceAttribution(
                              'OpenStreetMap contributors',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // ==================================================
                // CENTRE CROSSHAIR
                // ==================================================

                const IgnorePointer(
                  child: Center(
                    child: Icon(
                      Icons.add_rounded,
                      size: 38,
                      color:
                          Colors.black87,
                      shadows: [
                        Shadow(
                          color:
                              Colors.white,
                          blurRadius: 5,
                        ),
                      ],
                    ),
                  ),
                ),

                // ==================================================
                // SAFE / CAUTION LEGEND
                // ==================================================

                const Positioned(
                  left: 12,
                  bottom: 12,
                  child: _Legend(),
                ),

                // ==================================================
                // REPORT LOADING INDICATOR
                // ==================================================

                if (_reportsLoading)
                  const Positioned(
                    top: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: _LoadingPill(),
                    ),
                  ),

                // ==================================================
                // SEARCH MOVED AREA
                // ==================================================

                if (_areaMoved &&
                    !_reportsLoading &&
                    !_tileError)
                  Positioned(
                    top: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child:
                          FilledButton.icon(
                        onPressed:
                            _searchThisArea,
                        icon: const Icon(
                          Icons
                              .search_rounded,
                          size: 18,
                        ),
                        label:
                            const Text(
                          'Search this area',
                        ),
                      ),
                    ),
                  ),

                // ==================================================
                // TILE ERROR MESSAGE
                // ==================================================

                if (_tileError)
                  Positioned(
                    top: 12,
                    left: 16,
                    right: 16,
                    child:
                        _MapErrorBanner(
                      onRetry:
                          _retryMapTiles,
                    ),
                  ),
              ],
            ),
    );
  }
}

// ============================================================
// MAP ERROR BANNER
// ============================================================

class _MapErrorBanner
    extends StatelessWidget {
  const _MapErrorBanner({
    required this.onRetry,
  });

  final VoidCallback onRetry;

  @override
  Widget build(
    BuildContext context,
  ) {
    return Material(
      elevation: 6,
      borderRadius:
          BorderRadius.circular(18),
      child: Container(
        padding:
            const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color:
              Theme.of(context)
                  .colorScheme
                  .surface,
          borderRadius:
              BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            const Icon(
              Icons
                  .map_outlined,
              color:
                  Colors.orange,
            ),

            const SizedBox(
              width: 10,
            ),

            const Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                children: [
                  Text(
                    'Map tiles could not load',
                    style: TextStyle(
                      fontWeight:
                          FontWeight
                              .w700,
                    ),
                  ),
                  SizedBox(
                    height: 2,
                  ),
                  Text(
                    'Check your internet connection and retry.',
                    style:
                        TextStyle(
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(
              width: 8,
            ),

            TextButton(
              onPressed:
                  onRetry,
              child:
                  const Text(
                'Retry',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// REPORT LOADING PILL
// ============================================================

class _LoadingPill
    extends StatelessWidget {
  const _LoadingPill();

  @override
  Widget build(
    BuildContext context,
  ) {
    return Material(
      elevation: 3,
      borderRadius:
          BorderRadius.circular(30),
      child: Container(
        padding:
            const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color:
              Theme.of(context)
                  .colorScheme
                  .surface,
          borderRadius:
              BorderRadius.circular(
            30,
          ),
        ),
        child: const Row(
          mainAxisSize:
              MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child:
                  CircularProgressIndicator(
                strokeWidth: 2,
              ),
            ),
            SizedBox(
              width: 9,
            ),
            Text(
              'Loading reports…',
              style: TextStyle(
                fontSize: 12,
                fontWeight:
                    FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// MAP LEGEND
// ============================================================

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
          vertical: 9,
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

            SizedBox(
              width: 4,
            ),

            Text(
              'Safe',
            ),

            SizedBox(
              width: 12,
            ),

            Icon(
              Icons.circle,
              color:
                  Colors.redAccent,
              size: 12,
            ),

            SizedBox(
              width: 4,
            ),

            Text(
              'Caution',
            ),
          ],
        ),
      ),
    );
  }
}