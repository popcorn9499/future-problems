import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/map_models.dart';

/// Turns rides into map markers: a pickup area circle per ride, or one grouped
/// marker where circles would overlap at the current zoom.
class RideMarkerBuilder {
  const RideMarkerBuilder({
    required this.onRideTap,
    required this.onClusterTap,
  });

  final ValueChanged<MapRideItem> onRideTap;
  final ValueChanged<RideCluster> onClusterTap;

  List<Marker> build(Iterable<MapRideItem> rides, double zoom) => [
    for (final cluster in RideCluster.group(rides, zoom))
      cluster.items.length == 1
          ? _rideMarker(cluster.items.single, cluster, zoom)
          : _clusterMarker(cluster, zoom),
  ];

  Marker _rideMarker(MapRideItem item, RideCluster cluster, double zoom) {
    final diameter = _MapGeometry.circleDiameterPx(cluster.center, zoom);
    return Marker(
      point: cluster.center,
      width: diameter,
      height: diameter,
      alignment: Alignment.center,
      child: _PickupAreaMarker(
        color: rideColor(isOffer: item.isOffer),
        diameter: diameter,
        onTap: () => onRideTap(item),
      ),
    );
  }

  Marker _clusterMarker(RideCluster cluster, double zoom) {
    // Orange = all offers, blue = all requests, purple = a mix
    final MaterialColor color = cluster.allOffers
        ? Colors.orange
        : cluster.allRequests
        ? Colors.blue
        : Colors.purple;

    final double bodySize = math.max(
      _MapGeometry.circleDiameterPx(cluster.center, zoom),
      40,
    );
    const double badgeSpace = _ClusterMarker.badgeHeight + 2;

    return Marker(
      point: cluster.center,
      width: math.max(bodySize, 60),
      // Room for the count badge above, mirrored below so the body stays centered
      height: bodySize + badgeSpace * 2,
      alignment: Alignment.center,
      child: _ClusterMarker(
        color: color,
        count: cluster.items.length,
        bodySize: bodySize,
        onTap: () => onClusterTap(cluster),
      ),
    );
  }
}

/// A group of rides that are too close together to show separately.
class RideCluster {
  RideCluster._(MapRideItem first, math.Point<double> px) {
    _add(first, px);
  }

  /// Markers closer than this on screen are merged into one.
  static const double clusterRadiusPx = 48;

  /// Groups rides whose markers would overlap on screen at [zoom].
  static List<RideCluster> group(Iterable<MapRideItem> rides, double zoom) {
    final clusters = <RideCluster>[];

    for (final item in rides) {
      final px = _MapGeometry.project(item.point, zoom);
      final threshold = math.max(
        clusterRadiusPx,
        _MapGeometry.circleDiameterPx(item.point, zoom) * 0.75,
      );

      final target = clusters
          .where((c) => c.pixelCenter.distanceTo(px) <= threshold)
          .firstOrNull;
      if (target == null) {
        clusters.add(RideCluster._(item, px));
      } else {
        target._add(item, px);
      }
    }
    return clusters;
  }

  final List<MapRideItem> items = [];
  double _latSum = 0, _lngSum = 0, _xSum = 0, _ySum = 0;

  void _add(MapRideItem item, math.Point<double> px) {
    items.add(item);
    _latSum += item.point.latitude;
    _lngSum += item.point.longitude;
    _xSum += px.x;
    _ySum += px.y;
  }

  /// Average of the members' positions.
  LatLng get center => LatLng(_latSum / items.length, _lngSum / items.length);

  math.Point<double> get pixelCenter =>
      math.Point(_xSum / items.length, _ySum / items.length);

  bool get allOffers => items.every((i) => i.isOffer);
  bool get allRequests => items.every((i) => !i.isOffer);

  List<MapRideItem> get requests => items.where((i) => !i.isOffer).toList();
  List<MapRideItem> get offers => items.where((i) => i.isOffer).toList();
}

/// Screen-space maths for pickup area markers.
abstract final class _MapGeometry {
  /// Radius of the pickup area around the approximate point from the API.
  static const double privacyRadiusMeters = 500;
  static const double minCircleDiameterPx = 28;
  static const double maxCircleDiameterPx = 400;

  /// Circle size on screen for the privacy radius at [zoom].
  static double circleDiameterPx(LatLng at, double zoom) {
    final metersPerPixel =
        156543.03392 *
        math.cos(at.latitude * math.pi / 180) /
        math.pow(2, zoom);
    return (2 * privacyRadiusMeters / metersPerPixel)
        .clamp(minCircleDiameterPx, maxCircleDiameterPx)
        .toDouble();
  }

  /// Web Mercator projection to screen pixels at [zoom].
  static math.Point<double> project(LatLng p, double zoom) {
    final scale = 256.0 * math.pow(2, zoom);
    final x = (p.longitude + 180.0) / 360.0 * scale;
    final latRad = p.latitude * math.pi / 180.0;
    final y =
        (1 - math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) /
        2 *
        scale;
    return math.Point(x, y);
  }
}

/// Interactive pickup area marker for a single ride.
class _PickupAreaMarker extends StatefulWidget {
  const _PickupAreaMarker({
    required this.color,
    required this.diameter,
    required this.onTap,
  });

  final MaterialColor color;
  final double diameter;
  final VoidCallback onTap;

  @override
  State<_PickupAreaMarker> createState() => _PickupAreaMarkerState();
}

class _PickupAreaMarkerState extends State<_PickupAreaMarker> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isHovered ? 1.08 : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: widget.diameter,
            height: widget.diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: _isHovered ? 0.45 : 0.3),
              border: Border.all(
                color: widget.color.shade700,
                width: _isHovered ? 3 : 2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Double-ring pickup area marker with a ride count.
class _ClusterMarker extends StatefulWidget {
  const _ClusterMarker({
    required this.color,
    required this.count,
    required this.bodySize,
    required this.onTap,
  });

  static const double badgeHeight = 22;

  final MaterialColor color;
  final int count;
  final double bodySize;
  final VoidCallback onTap;

  @override
  State<_ClusterMarker> createState() => _ClusterMarkerState();
}

class _ClusterMarkerState extends State<_ClusterMarker> {
  bool _isHovered = false;

  Widget _buildCircleBody() {
    // Double ring: dark outer ring, white gap, filled inner circle
    return Container(
      width: widget.bodySize,
      height: widget.bodySize,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: widget.color.shade800, width: 3),
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withValues(alpha: _isHovered ? 0.6 : 0.45),
          border: Border.all(color: Colors.white, width: 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isHovered ? 1.12 : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Fill the whole marker so the badge sits above the body
              const SizedBox.expand(),
              _buildCircleBody(),
              // Count badge above the body
              Positioned(
                top: 0,
                child: Container(
                  height: _ClusterMarker.badgeHeight,
                  constraints: const BoxConstraints(
                    minWidth: _ClusterMarker.badgeHeight,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    '${widget.count}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
