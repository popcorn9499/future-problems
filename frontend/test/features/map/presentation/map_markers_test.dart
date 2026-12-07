import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gobison/features/map/models/map_models.dart';
import 'package:gobison/features/map/presentation/map_markers.dart';
import 'package:latlong2/latlong.dart';

// About 2 km apart: one marker at zoom 9, separate markers at zoom 14.
const _winnipeg = LatLng(49.8951, -97.1384);
const _nearby = LatLng(49.8951, -97.1084);
const _brandon = LatLng(49.8485, -99.9501);

MapRideItem _ride(LatLng point, {bool isOffer = false}) =>
    MapRideItem(point: point, isOffer: isOffer, details: {});

void main() {
  group('RideCluster.group', () {
    test('keeps distant rides apart', () {
      final clusters = RideCluster.group([
        _ride(_winnipeg),
        _ride(_brandon),
      ], 9);

      expect(clusters, hasLength(2));
      expect(clusters.every((c) => c.items.length == 1), isTrue);
    });

    test('groups nearby rides only when they would overlap', () {
      final rides = [_ride(_winnipeg), _ride(_nearby)];

      expect(RideCluster.group(rides, 9), hasLength(1));
      expect(RideCluster.group(rides, 14), hasLength(2));
    });

    test('centers the group on the average position', () {
      final cluster = RideCluster.group([
        _ride(_winnipeg),
        _ride(_nearby),
      ], 9).single;

      expect(cluster.center.latitude, closeTo(49.8951, 1e-9));
      expect(cluster.center.longitude, closeTo(-97.1234, 1e-9));
      expect(cluster.pixelCenter.x, isPositive);
    });

    test('reports which kinds of rides it holds', () {
      final request = _ride(_winnipeg);
      final offer = _ride(_winnipeg, isOffer: true);

      final mixed = RideCluster.group([request, offer], 9).single;
      expect(mixed.allOffers, isFalse);
      expect(mixed.allRequests, isFalse);
      expect(mixed.requests, [request]);
      expect(mixed.offers, [offer]);

      final offers = RideCluster.group([offer, offer], 9).single;
      expect(offers.allOffers, isTrue);
      expect(offers.requests, isEmpty);

      final requests = RideCluster.group([request, request], 9).single;
      expect(requests.allRequests, isTrue);
    });

    test('returns nothing for no rides', () {
      expect(RideCluster.group(const [], 9), isEmpty);
    });
  });

  group('RideMarkerBuilder', () {
    final tappedRides = <MapRideItem>[];
    final tappedClusters = <RideCluster>[];
    final builder = RideMarkerBuilder(
      onRideTap: tappedRides.add,
      onClusterTap: tappedClusters.add,
    );

    setUp(() {
      tappedRides.clear();
      tappedClusters.clear();
    });

    Future<void> pumpMarker(WidgetTester tester, Marker marker) {
      return tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: marker.width,
              height: marker.height,
              child: marker.child,
            ),
          ),
        ),
      );
    }

    /// Whether a circle with this border colour is on screen.
    bool hasBorder(WidgetTester tester, Color color) {
      return tester.widgetList<Container>(find.byType(Container)).any((c) {
        final decoration = c.decoration;
        return decoration is BoxDecoration &&
            decoration.border is Border &&
            (decoration.border! as Border).top.color == color;
      });
    }

    test('builds one marker per ride or group', () {
      expect(builder.build(const [], 9), isEmpty);
      expect(
        builder.build([_ride(_winnipeg), _ride(_brandon)], 9),
        hasLength(2),
      );
      expect(
        builder.build([_ride(_winnipeg), _ride(_nearby)], 9),
        hasLength(1),
      );
    });

    test('sizes the pickup area for the zoom, within limits', () {
      double size(double zoom) =>
          builder.build([_ride(_winnipeg)], zoom).single.width;

      // Tiny at low zoom, so it is held at the minimum
      expect(size(5), 28);
      // About 1 km across at zoom 14 (6.1 m per pixel)
      expect(size(14), closeTo(162, 2));
      // Capped when zoomed far in
      expect(size(20), 400);

      final marker = builder.build([_ride(_winnipeg)], 14).single;
      expect(marker.height, marker.width);
      expect(marker.point, _winnipeg);
    });

    testWidgets('a single ride marker opens that ride and reacts to hover', (
      tester,
    ) async {
      final ride = _ride(_winnipeg, isOffer: true);
      final marker = builder.build([ride], 14).single;
      await pumpMarker(tester, marker);

      expect(hasBorder(tester, Colors.orange.shade700), isTrue);

      AnimatedScale scale() =>
          tester.widget<AnimatedScale>(find.byType(AnimatedScale));
      expect(scale().scale, 1.0);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(AnimatedScale)));
      await tester.pumpAndSettle();
      expect(scale().scale, 1.08);

      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(scale().scale, 1.0);

      await tester.tap(find.byType(AnimatedScale));
      expect(tappedRides, [ride]);
      expect(tappedClusters, isEmpty);
    });

    testWidgets('a request marker is blue', (tester) async {
      await pumpMarker(tester, builder.build([_ride(_winnipeg)], 14).single);

      expect(hasBorder(tester, Colors.blue.shade700), isTrue);
    });

    for (final (name, offers, color) in [
      ('offers', [true, true], Colors.orange),
      ('requests', [false, false], Colors.blue),
      ('a mix', [true, false], Colors.purple),
    ]) {
      testWidgets('a group of $name shows its count and colour', (
        tester,
      ) async {
        final rides = [
          for (final isOffer in offers) _ride(_winnipeg, isOffer: isOffer),
        ];
        final marker = builder.build(rides, 9).single;

        // At zoom 9 the circle is held at 40px, the marker is at least 60px
        // wide, and 24px is kept above and below for the count badge.
        expect(marker.width, 60);
        expect(marker.height, 40 + 24 * 2);

        await pumpMarker(tester, marker);
        expect(find.text('2'), findsOneWidget);
        expect(hasBorder(tester, color.shade800), isTrue);

        await tester.tap(find.byType(AnimatedScale));
        expect(tappedClusters.single.items, rides);
        expect(tappedRides, isEmpty);
      });
    }

    testWidgets('a group marker grows on hover', (tester) async {
      await pumpMarker(
        tester,
        builder.build([_ride(_winnipeg), _ride(_winnipeg)], 9).single,
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(AnimatedScale)));
      await tester.pumpAndSettle();

      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1.12,
      );

      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1.0,
      );
    });
  });
}
