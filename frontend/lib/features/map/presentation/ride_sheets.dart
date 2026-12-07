import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/models/ride_agreement.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/avatar_color_option.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../messages/models/conversation.dart';
import '../../profile/presentation/profile_popup.dart';
import '../../profile/profile_service.dart';
import '../map_controller.dart';
import '../models/map_models.dart';
import 'map_markers.dart';

/// Opens the details sheet for [item]. Completes with a conversation when the
/// user tapped Message, so the caller can open the chat.
Future<Conversation?> showRideDetailsSheet(
  BuildContext context, {
  required MapRideItem item,
  required CarpoolMapController controller,
  required String currentUserId,
  ProfileService? profileService,
}) {
  return showModalBottomSheet<Conversation>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _RideDetailsSheet(
      item: item,
      controller: controller,
      currentUserId: currentUserId,
      profileService: profileService,
    ),
  );
}

/// Schedule, days, notes and poster of a ride, with Message and join actions.
class _RideDetailsSheet extends StatefulWidget {
  const _RideDetailsSheet({
    required this.item,
    required this.controller,
    required this.currentUserId,
    this.profileService,
  });

  final MapRideItem item;
  final CarpoolMapController controller;
  final String currentUserId;
  final ProfileService? profileService;

  @override
  State<_RideDetailsSheet> createState() => _RideDetailsSheetState();
}

typedef _Poster = ({String firstName, String lastName, String? avatarColor});

class _RideDetailsSheetState extends State<_RideDetailsSheet> {
  bool _isOpeningChat = false;
  bool _isSubmittingJoinRequest = false;
  bool _isCancellingJoinRequest = false;

  /// null = no request yet, otherwise PENDING / ACCEPTED / DECLINED
  String? _joinRequestStatus;
  String? _joinRequestError;
  String? _chatError;

  MapRideItem get _item => widget.item;
  Map<String, dynamic> get _details => widget.item.details;

  String get _posterId {
    final id = _details['userId'];
    return id is String ? id.trim() : '';
  }

  bool get _isOwnPosting =>
      _posterId.isNotEmpty &&
      _posterId.toLowerCase() == widget.currentUserId.toLowerCase();
  bool get _canMessage => _posterId.isNotEmpty && !_isOwnPosting;
  bool get _canJoin => !_isOwnPosting;

  @override
  void initState() {
    super.initState();
    _joinRequestStatus = _details['joinRequestStatus'] as String?;
  }

  // =============================== Actions ===============================

  Future<void> _openChat() async {
    if (_isOpeningChat) return;
    setState(() {
      _isOpeningChat = true;
      _chatError = null;
    });
    try {
      final chat = await widget.controller.startConversation(_posterId);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(chat);
      }
    } catch (_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      setState(() {
        _isOpeningChat = false;
        _chatError = 'Could not open the chat. Try again.';
      });
    }
  }

  Future<void> _submitJoinRequest() async {
    if (_isSubmittingJoinRequest || _joinRequestStatus != null) return;
    setState(() {
      _isSubmittingJoinRequest = true;
      _joinRequestError = null;
    });

    final outcome = await widget.controller.submitJoinRequest(_item);
    if (!mounted) return;
    setState(() {
      _isSubmittingJoinRequest = false;
      _applyOutcome(outcome);
    });
  }

  Future<void> _cancelJoinRequest() async {
    if (_isCancellingJoinRequest || _joinRequestStatus != 'PENDING') return;
    setState(() {
      _isCancellingJoinRequest = true;
      _joinRequestError = null;
    });

    final outcome = await widget.controller.cancelJoinRequest(_item);
    if (!mounted) return;
    setState(() {
      _isCancellingJoinRequest = false;
      _applyOutcome(outcome);
    });
  }

  void _applyOutcome(JoinRequestOutcome outcome) {
    if (outcome.updated) {
      _joinRequestStatus = outcome.status;
    } else {
      _joinRequestError = outcome.error;
    }
  }

  // ================================= UI ==================================

  @override
  Widget build(BuildContext context) {
    final days = _item.daysOfWeek;
    final notes = formatDetailValue(_details['description']).trim();
    final badges = _offerBadges();
    final poster = _posterFrom(_details);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const Divider(),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _RideSchedule(item: _item),
                    if (days.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Days',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      _DayBubbles(activeDays: days),
                      const SizedBox(height: 6),
                    ],
                    if (badges.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: badges,
                        ),
                      ),
                    if (notes.isNotEmpty) ...[
                      const Divider(height: 24),
                      const Text(
                        'Ride notes',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(notes),
                    ],
                    if (poster != null) ...[
                      const Divider(height: 24),
                      _buildPoster(poster),
                    ],
                  ],
                ),
              ),
              if (_chatError != null) Text(_chatError!),
              if (_joinRequestError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _joinRequestError!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              if (_joinRequestStatus != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _joinStatusMessage(_joinRequestStatus!),
                    style: TextStyle(
                      color: _joinRequestStatus == 'DECLINED'
                          ? Colors.red
                          : Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (_canMessage || _canJoin) ...[
                const Divider(height: 24),
                _buildActions(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final color = rideColor(isOffer: _item.isOffer);
    return Row(
      children: [
        Icon(Icons.location_pin, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _item.isOffer ? 'Ride offer' : 'Ride request',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }

  List<Widget> _offerBadges() {
    if (!_item.isOffer) return const [];
    final passengerCount = _details['passengerNum'];
    return [
      if (passengerCount is int && passengerCount > 0)
        Chip(
          avatar: const Icon(Icons.people_outline),
          label: Text(
            'Up to $passengerCount passenger${passengerCount == 1 ? '' : 's'}',
          ),
        ),
      if (_details['askingForDrivers'] == true)
        const Chip(
          avatar: Icon(Icons.directions_car_outlined),
          label: Text('Looking for other drivers'),
        ),
    ];
  }

  /// Null when the poster has no first name to show.
  static _Poster? _posterFrom(Map<String, dynamic> details) {
    final poster = details['poster'];
    if (poster is! Map) return null;
    String field(String key) =>
        poster[key] is String ? (poster[key] as String).trim() : '';
    final firstName = field('firstName');
    if (firstName.isEmpty) return null;
    return (
      firstName: firstName,
      lastName: field('lastName'),
      avatarColor: poster['avatarColor'] is String
          ? poster['avatarColor'] as String
          : null,
    );
  }

  Widget _buildPoster(_Poster poster) {
    return Row(
      children: [
        UserAvatar(
          firstName: poster.firstName,
          lastName: poster.lastName,
          radius: 18,
          backgroundColor: AvatarColorOption.getBackgroundColor(
            poster.avatarColor,
          ),
          textColor: AvatarColorOption.getTextColor(poster.avatarColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Posted by'),
              InkWell(
                onTap: _posterId.isEmpty
                    ? null
                    : () => showProfilePopup(
                        context,
                        member: AgreementMember(
                          id: _posterId,
                          firstName: poster.firstName,
                          lastName: poster.lastName,
                        ),
                        currentUserId: widget.currentUserId,
                        service: widget.profileService,
                      ),
                child: Text(
                  '${poster.firstName} ${poster.lastName}'.trim(),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActions() {
    return OverflowBar(
      alignment: MainAxisAlignment.end,
      overflowAlignment: OverflowBarAlignment.end,
      spacing: 12,
      overflowSpacing: 8,
      children: [
        if (_canMessage)
          OutlinedButton(
            onPressed: _isOpeningChat ? null : _openChat,
            child: Text(_isOpeningChat ? 'Opening chat…' : 'Message'),
          ),
        if (_canJoin)
          if (_joinRequestStatus == 'PENDING')
            OutlinedButton(
              onPressed: _isCancellingJoinRequest ? null : _cancelJoinRequest,
              child: Text(
                _isCancellingJoinRequest
                    ? 'Cancelling...'
                    : 'Cancel Join Request',
              ),
            )
          else
            FilledButton(
              onPressed: _isSubmittingJoinRequest || _joinRequestStatus != null
                  ? null
                  : _submitJoinRequest,
              child: Text(
                _joinButtonLabel(_joinRequestStatus, _isSubmittingJoinRequest),
              ),
            ),
      ],
    );
  }

  static String _joinButtonLabel(String? status, bool submitting) {
    if (submitting) return 'Submitting...';
    return switch (status) {
      'PENDING' => 'Request Pending',
      'ACCEPTED' => 'Joined',
      'DECLINED' => 'Request Declined',
      _ => 'Ask to Join Ride',
    };
  }

  static String _joinStatusMessage(String status) => switch (status) {
    'ACCEPTED' => 'You have joined this ride.',
    'DECLINED' => 'The poster declined your request.',
    _ => 'Your join request has been sent. Waiting for the poster to respond.',
  };
}

/// Lists every ride inside a grouped marker. Closes and calls [onRideSelected]
/// when the user picks one.
Future<void> showClusterPickerSheet(
  BuildContext context, {
  required RideCluster cluster,
  required ValueChanged<MapRideItem> onRideSelected,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) =>
        _ClusterPickerSheet(cluster: cluster, onRideSelected: onRideSelected),
  );
}

class _ClusterPickerSheet extends StatelessWidget {
  const _ClusterPickerSheet({
    required this.cluster,
    required this.onRideSelected,
  });

  final RideCluster cluster;
  final ValueChanged<MapRideItem> onRideSelected;

  @override
  Widget build(BuildContext context) {
    final requests = cluster.requests;
    final offers = cluster.offers;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.6,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
              child: Row(
                children: [
                  const Icon(Icons.layers),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Rides in this area',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                '${offers.length} offer${offers.length == 1 ? '' : 's'} · '
                '${requests.length} request${requests.length == 1 ? '' : 's'}',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ),
            const Divider(),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                children: [
                  for (final (label, subtitle, items) in [
                    (
                      'Ride requests',
                      'Riders in this section are seeking rides.',
                      requests,
                    ),
                    (
                      'Ride offers',
                      'Riders in this section are offering rides.',
                      offers,
                    ),
                  ])
                    if (items.isNotEmpty) ...[
                      _SectionHeader(
                        label: '$label (${items.length})',
                        subtitle: subtitle,
                      ),
                      for (final item in items) ...[
                        _ClusterRideRow(
                          item: item,
                          onTap: () {
                            Navigator.pop(context);
                            onRideSelected(item);
                          },
                        ),
                        const Divider(height: 1),
                      ],
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.subtitle});

  final String label;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }
}

/// One ride in the cluster list: city, direction, days and times.
class _ClusterRideRow extends StatelessWidget {
  const _ClusterRideRow({required this.item, required this.onTap});

  final MapRideItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = item.details;
    final rideType = item.rideType;
    final city = formatDetailValue(details['city']).trim();
    final arrival = formatRideTime(context, details['arrivalTime']).trim();
    final departure = formatRideTime(context, details['departureTime']).trim();
    final times = [
      if (rideType != 'departing' && arrival.isNotEmpty) 'Arrive by $arrival',
      if (rideType != 'arriving' && departure.isNotEmpty) 'Leave at $departure',
    ];
    final direction = rideTypeLabel(rideType);
    final days = item.daysOfWeek;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 540;
        final bubbles = days.isEmpty
            ? null
            : _DayBubbles(activeDays: days, scale: 0.8);
        final textTheme = Theme.of(context).textTheme;

        return Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(
                    Icons.location_pin,
                    color: rideColor(isOffer: item.isOffer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          city.isEmpty ? 'Location unavailable' : city,
                          style: textTheme.bodyLarge,
                        ),
                        if (direction.isNotEmpty)
                          Text(direction, style: textTheme.bodyMedium),
                        if (!wide && bubbles != null) ...[
                          const SizedBox(height: 6),
                          bubbles,
                        ],
                      ],
                    ),
                  ),
                  if (wide && bubbles != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: bubbles,
                      ),
                    ),
                  ],
                  if (times.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: math.min(176, constraints.maxWidth * 0.42),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final time in times)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerEnd,
                              child: Text(time),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(width: 12),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "Offering a ride to campus" with the arrive/leave times underneath.
/// Shows the times side by side when there's room.
class _RideSchedule extends StatelessWidget {
  const _RideSchedule({required this.item});

  final MapRideItem item;

  @override
  Widget build(BuildContext context) {
    final details = item.details;
    final rideType = item.rideType;
    final direction = rideIntentLabel(
      isOffer: item.isOffer,
      rideType: rideType,
    );
    final theme = Theme.of(context);
    final times = [
      if (rideType != 'departing')
        (
          'Arrive at campus by',
          formatRideTime(context, details['arrivalTime']),
        ),
      if (rideType != 'arriving')
        ('Leave campus at', formatRideTime(context, details['departureTime'])),
    ].where((entry) => entry.$2.trim().isNotEmpty).toList();
    final directionStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );

    if (times.isEmpty) {
      if (direction.isEmpty) return const SizedBox.shrink();
      return Text(direction, style: directionStyle);
    }

    final entries = [
      for (final (label, time) in times)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$label:', style: theme.textTheme.labelLarge),
              Text(
                time,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
    ];

    return Container(
      padding: const EdgeInsets.all(8),
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (direction.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
              child: Text(direction, style: directionStyle),
            ),
          LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth >= 340
                ? IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final entry in entries) Expanded(child: entry),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: entries,
                  ),
          ),
        ],
      ),
    );
  }
}

/// A row of weekday circles (M T W T F, plus Sa/Su when active), with the
/// ride's days filled in.
class _DayBubbles extends StatelessWidget {
  const _DayBubbles({required this.activeDays, this.scale = 1});

  /// Uppercase day names, e.g. MONDAY.
  final Set<String> activeDays;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final size = (compact ? 28.0 : 32.0) * scale;
    final spacing = (compact ? 5.0 : 7.0) * scale;
    final days = [
      ('MONDAY', 'M'),
      ('TUESDAY', 'T'),
      ('WEDNESDAY', 'W'),
      ('THURSDAY', 'T'),
      ('FRIDAY', 'F'),
      if (activeDays.contains('SATURDAY')) ('SATURDAY', 'Sa'),
      if (activeDays.contains('SUNDAY')) ('SUNDAY', 'Su'),
    ];

    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final (day, letter) in days)
          _bubble(
            letter,
            active: activeDays.contains(day),
            size: size,
            compact: compact,
          ),
      ],
    );
  }

  Widget _bubble(
    String letter, {
    required bool active,
    required double size,
    required bool compact,
  }) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? AppColors.primary : Colors.transparent,
        border: Border.all(
          color: active ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: math.max(9.0, (compact ? 12.0 : 13.0) * scale),
          fontWeight: FontWeight.w600,
          color: active ? Colors.white : AppColors.textSecondary,
        ),
      ),
    );
  }
}
