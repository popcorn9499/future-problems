import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/user.dart';
import '../../../core/navigation/no_animation_page_route.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/login_page.dart';
import '../../messages/presentation/chat_page.dart';
import '../../profile/profile_service.dart';
import '../map_controller.dart';
import '../models/map_models.dart';
import 'map_filter_bar.dart';
import 'map_markers.dart';
import 'ride_sheets.dart';

/// Map of ride requests and offers around Manitoba, with filters above it.
class CarpoolMultiSourceMapPage extends StatefulWidget {
  const CarpoolMultiSourceMapPage({
    super.key,
    required this.user,
    this.profileService,
  });

  final User user;
  final ProfileService? profileService;

  @override
  State<CarpoolMultiSourceMapPage> createState() =>
      _CarpoolMultiSourceMapPageState();
}

class _CarpoolMultiSourceMapPageState extends State<CarpoolMultiSourceMapPage> {
  static const double _initialZoom = 9.0;

  // Geographic bounding box for Manitoba (Southwest to Northeast corners)
  static final LatLngBounds _manitobaBounds = LatLngBounds(
    const LatLng(49.0, -102.0), // Southwest corner (US/SK border)
    const LatLng(60.0, -88.9), // Northeast corner (NU border / Hudson Bay)
  );

  late final CarpoolMapController _controller;
  late final RideMarkerBuilder _markerBuilder;

  // Markers are regrouped from the loaded rides whenever this changes.
  double _currentZoom = _initialZoom;
  bool _errorDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _controller = CarpoolMapController()..loadRides();
    _markerBuilder = RideMarkerBuilder(
      onRideTap: _openRideDetails,
      onClusterTap: _openClusterPicker,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ============================ Navigation ============================

  Future<void> _openRideDetails(MapRideItem item) async {
    final conversation = await showRideDetailsSheet(
      context,
      item: item,
      controller: _controller,
      currentUserId: widget.user.id,
      profileService: widget.profileService,
    );
    if (!mounted || conversation == null) return;

    final chatController = _controller.createMessagingController();
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ChatPage(
            conversation: conversation,
            currentUserId: widget.user.id,
            controller: chatController,
          ),
        ),
      );
    } finally {
      chatController.dispose();
    }
  }

  void _openClusterPicker(RideCluster cluster) {
    showClusterPickerSheet(
      context,
      cluster: cluster,
      onRideSelected: _openRideDetails,
    );
  }

  Future<void> _signIn() async {
    await _controller.clearSession();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      NoAnimationPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  // ============================== Errors ==============================

  /// Shows the error dialog once this page is visible and on top. [context]
  /// must be a build context so the page re-checks when it becomes visible.
  void _maybeShowErrorDialog(BuildContext context) {
    if (_errorDialogOpen ||
        !_controller.hasLoadError ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _errorDialogOpen ||
          !_controller.hasLoadError ||
          !TickerMode.valuesOf(this.context).enabled ||
          ModalRoute.of(this.context)?.isCurrent == false) {
        return;
      }
      _showErrorDialog();
    });
  }

  Future<void> _showErrorDialog() async {
    _errorDialogOpen = true;
    final generation = _controller.loadGeneration;
    final retry = await _showLoadErrorDialog(
      context,
      sessionExpired: _controller.sessionExpired,
      message: _controller.errorMessage,
      onSignIn: _signIn,
    );
    if (!mounted) return;
    setState(() => _errorDialogOpen = false);
    _controller.acknowledgeError(generation, retry: retry == true);
  }

  // ================================ UI ================================

  /// The map can report position changes while it is still laying out (e.g.
  /// when the camera constraint corrects the zoom), so setState is deferred
  /// to after the current frame instead of being called mid-build.
  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    final newZoom = camera.zoom;
    if ((newZoom - _currentZoom).abs() <= 0.05) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if ((newZoom - _currentZoom).abs() > 0.05) {
        setState(() => _currentZoom = newZoom);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              _maybeShowErrorDialog(context);
              return Column(
                children: [
                  MapFilterBar(controller: _controller),
                  const SizedBox(height: 12),
                  Expanded(child: _buildMap()),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMap() {
    final showNoResults =
        !_controller.isLoading &&
        _controller.rideItems.isEmpty &&
        !_controller.hasLoadError;

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.primary, width: 3.0),
        borderRadius: BorderRadius.circular(16.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14.0),
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: _controller.mapCenter,
                initialZoom: _initialZoom,
                minZoom: 5.0,
                // Cap zoom so pickup areas stay a sensible size.
                maxZoom: 14.0,
                onPositionChanged: _onPositionChanged,
                // containCenter keeps the view centered inside Manitoba at any
                // zoom. contain() can't be satisfied once the view is wider
                // than Manitoba itself.
                cameraConstraint: CameraConstraint.containCenter(
                  bounds: _manitobaBounds,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'net.popicraft.gobison',
                ),
                MarkerLayer(
                  markers: _markerBuilder.build(
                    _controller.rideItems,
                    _currentZoom,
                  ),
                ),
                const Align(
                  alignment: Alignment.bottomRight,
                  child: _MapAttribution(),
                ),
              ],
            ),
            if (_controller.isLoading)
              const Center(child: CircularProgressIndicator()),
            if (showNoResults) const _NoRidesBanner(),
          ],
        ),
      ),
    );
  }
}

class _NoRidesBanner extends StatelessWidget {
  const _NoRidesBanner();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 16,
      left: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          'No rides match the selected filters.',
          style: TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }
}

/// The credit OpenStreetMap requires: "© OpenStreetMap contributors", linking
/// to its copyright page. Small, but always visible on the map.
class _MapAttribution extends StatelessWidget {
  const _MapAttribution();

  static final _copyrightUrl = Uri.parse(
    'https://www.openstreetmap.org/copyright',
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Semantics(
        link: true,
        label: 'OpenStreetMap contributors, opens the copyright page',
        excludeSemantics: true,
        child: Material(
          color: colors.surface.withValues(alpha: 0.85),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: BorderSide(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () =>
                launchUrl(_copyrightUrl, mode: LaunchMode.externalApplication),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                '© OpenStreetMap contributors',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows why rides couldn't load. Completes with true when the user taps
/// Retry. When [sessionExpired], the dialog can't be dismissed and its only
/// action is [onSignIn].
Future<bool?> _showLoadErrorDialog(
  BuildContext context, {
  required bool sessionExpired,
  required String? message,
  required VoidCallback onSignIn,
}) {
  final text = sessionExpired
      ? 'Sign in again to continue using GoBison.'
      : message ?? '';

  return showDialog<bool>(
    context: context,
    barrierDismissible: !sessionExpired,
    builder: (dialogContext) => PopScope(
      canPop: !sessionExpired,
      child: AlertDialog(
        alignment: Alignment.center,
        constraints: const BoxConstraints(maxWidth: 400),
        scrollable: true,
        title: Text(
          sessionExpired ? 'Your session has ended' : 'Couldn’t load rides',
        ),
        content: Text(text, style: Theme.of(dialogContext).textTheme.bodyLarge),
        actions: [
          if (!sessionExpired)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Dismiss'),
            ),
          FilledButton(
            onPressed: sessionExpired
                ? onSignIn
                : () => Navigator.of(dialogContext).pop(true),
            child: Text(sessionExpired ? 'Sign in' : 'Retry'),
          ),
        ],
      ),
    ),
  );
}
