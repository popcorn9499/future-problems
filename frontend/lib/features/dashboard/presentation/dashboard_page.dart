import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/models/user.dart';
import '../../../core/models/ride_agreement.dart';
import '../../../core/navigation/tab_refresh.dart';
import '../../ride_request/presentation/edit_ride_request_dialog.dart';
import '../../ride_offer/ride_offer_service.dart';
import '../../ride_request/ride_request_service.dart';
import '../../profile/presentation/profile_popup.dart';
import '../../profile/profile_service.dart';
import '../dashboard_controller.dart';
import '../dashboard_service.dart';
import '../dashboard_ride_actions.dart';
import 'passenger_report_dialog.dart';
import 'pending_join_requests_dialog.dart';
import '../../join_rides/join_request_service.dart';
import 'widgets/dashboard_filters.dart';
import 'widgets/member_tap_scope.dart';
import 'widgets/message_state.dart';
import 'widgets/ticket_card.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.user,
    this.dashboardService,
    this.rideRequestService,
    this.rideOfferService,
    this.profileService,
    this.joinRequestService,


  });

  final User user;
  final DashboardService? dashboardService;
  final RideRequestService? rideRequestService;
  final RideOfferService? rideOfferService;
  final ProfileService? profileService;
  final JoinRequestService? joinRequestService;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final DashboardService _dashboardService;
  late final DashboardController _dashboardController;

  final Set<String> _selectedDays = {};
  TicketFilter _kind = TicketFilter.all;
  late final _requests = widget.rideRequestService ?? RideRequestService();
  late final _offers = widget.rideOfferService ?? RideOfferService();
  late final _profiles = widget.profileService ?? ProfileService();
  late final _actions = DashboardRideActions(offers: _offers, requests: _requests);

  bool _busy = false;

    @override
  void initState() {
    super.initState();

    _dashboardService = widget.dashboardService ?? DashboardService();
    _dashboardController = DashboardController(_dashboardService, joinRequestService: widget.joinRequestService,);
    _dashboardController.loadAgreements();
    _dashboardController.loadPendingJoinRequests();
    TabRefresh.dashboard.addListener(_reloadAgreements);
  }

  void _reloadAgreements() => _dashboardController.loadAgreements();
  
  void _showProfile(AgreementMember member, RideAgreement agreement) {
    final (:canReport, :reportsDriver) =
        _actions.reportEligibility(member, agreement, widget.user.email);
    showProfilePopup(
      context,
      member: member,
      currentUserId: widget.user.id,
      service: _profiles,
      reportActionBuilder: canReport
          ? (_) => RideReportButton(
              label: reportsDriver ? 'Report driver' : 'Report passenger',
              builder: (_) => RideReportDialog(
                agreement: agreement,
                target: RideReportTarget(member.id, isDriver: reportsDriver),
                reportedName: member.fullName,
                controller: _dashboardController,
              ),
            )
          : null,
    );
  }

  void _showPendingJoinRequests(List<RideAgreement> group) {
    showDialog<void>(
      context: context,
      builder: (context) => PendingJoinRequestsDialog(
        controller: _dashboardController,
        agreements: group,
      ),
    );
  }
  @override
  void dispose() {
    TabRefresh.dashboard.removeListener(_reloadAgreements);
    _dashboardController.dispose();
    super.dispose();
  }

  Future<void> _cancelRide(RideAgreement ride) async {
    if (_busy) return;
    setState(() => _busy = true);
    final kind = ride.listingType == 'OFFER' ? 'offer' : 'request';
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(
            ride.roundTripId == null ? 'Cancel $kind?' : 'Cancel both legs?',
          ),
          content: const Text('Anyone who joined will lose this ride arrangement.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Keep ride'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Yes, cancel'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      final cancelled = await _actions.cancelOnServer(ride);
      if (!mounted) return;
      if (!cancelled) throw StateError('Cancellation was not confirmed');
      await _dashboardController.loadAgreements();
      if (!mounted) return;
      final suffix = _dashboardController.errorMessage == null ? '' : ' Pull to refresh your dashboard.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ride $kind cancelled.$suffix')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not confirm cancellation. Refresh to check your ride.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leaveArrangement(RideAgreement ride) async {
    final agreementId = ride.id;
    if (_busy || agreementId == null) return;
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Leave arrangement?'),
          content: Text(
            ride.roundTripId == null
                ? 'You will no longer be part of this ride arrangement.'
                : 'You will leave both legs of this round-trip arrangement.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Stay'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Leave arrangement'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await _dashboardController.leaveArrangement(agreementId);
      if (!mounted) return;
      final suffix = _dashboardController.errorMessage == null ? '' : ' Pull to refresh your dashboard.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You left the ride arrangement.$suffix')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not leave the arrangement. Refresh to check your ride.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  
  Future<void> _editRide(RideAgreement ride, List<RideAgreement> editable) async {
    if (_busy || editable.isEmpty) return;
    setState(() => _busy = true);
    final isOffer = ride.listingType == 'OFFER';
    final kind = isOffer ? 'offer' : 'request';
    try {
      final legs = _actions.legsToEdit(ride, editable);
      final details = await _actions.loadDetails(ride, legs);
      if (!mounted) return;
      _actions.validateDetails(ride, legs, details);

      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => isOffer
            ? EditRideRequestDialog.offer(legs: details, service: _offers)
            : EditRideRequestDialog(legs: details, service: _requests),
      );
      if (!mounted || saved != true) return;
      await _dashboardController.loadAgreements();
      if (!mounted) return;
      final suffix = _dashboardController.errorMessage == null ? '' : ' Pull to refresh your dashboard.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ride $kind updated.$suffix')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to open this $kind. Refresh and try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildBody() {
    final controller = _dashboardController;
    final filteredAgreements = controller.getFilteredAgreements(_selectedDays, kind: _kind);

    if (controller.isLoading && controller.agreements.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (controller.errorMessage != null &&
        controller.agreements.isEmpty) {
      return MessageState(
        icon: Icons.error_outline,
        iconColor: AppColors.error,
        title: 'Something went wrong',
        message: controller.errorMessage!,
        actionLabel: 'Try again',
        onAction: controller.loadAgreements,
      );
    }

        if (controller.agreements.isEmpty) {
      return const MessageState(
        icon: Icons.confirmation_number_outlined,
        iconColor: AppColors.primary,
        title: 'Nothing here yet',
        message:
            "Rides you've agreed on, and the offers and requests you post, "
            'will show up here.',
      );
    }

    final groupedAgreements = _actions.groupAgreements(filteredAgreements);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: controller.loadAgreements,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: ListView.separated(
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
            ),
            itemCount: groupedAgreements.isEmpty
                ? 2
                : groupedAgreements.length + 1,
            separatorBuilder: (context, index) =>
                const SizedBox(height: 16),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KindFilter(
                      selected: _kind,
                      onChanged: (kind) => setState(() => _kind = kind),
                    ),
                    const SizedBox(height: 16),
                    DayFilter(
                      savedDays: controller.agreements.expand((ride) => ride.daysOfWeek),
                      selectedDays: _selectedDays,
                      onDaySelected: (day) {
                        setState(() {
                          if (_selectedDays.contains(day)) {
                            _selectedDays.remove(day);
                          } else {
                            _selectedDays.add(day);
                          }
                        });
                      },
                      onClear: () {
                        setState(() {
                          _selectedDays.clear();
                        });
                      },
                    ),
                  ],
                );
              }

              if (groupedAgreements.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: MessageState(
                    icon: Icons.event_busy_outlined,
                    iconColor: AppColors.textSecondary,
                    title: 'No matching rides',
                    message:
                        'Nothing matches your current filters. ',
                  ),
                );
              }

              final group = groupedAgreements[index - 1];

              final ride = group.first;
              final ticket = group.length == 1
                  ? TicketCard(agreement: ride, currentUserId: widget.user.email)
                  : RoundTripGroup(agreements: group, currentUserId: widget.user.email);

              if (group.every((leg) => leg.status.toUpperCase() == 'CANCELLED')) {
                return ticket;
              }

              if (!ride.createdByCurrentUser) {
                if (ride.id == null ||
                    (ride.listingType != 'REQUEST' && ride.listingType != 'OFFER')) {
                  return ticket;
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ticket,
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _busy ? null : () => _leaveArrangement(ride),
                        child: const Text('Leave arrangement'),
                      ),
                    ),
                  ],
                );
              }

              if (ride.listingType != 'REQUEST' && ride.listingType != 'OFFER') {
                return ticket;
              }

              final editable = _actions.editableLegs(
                ride,
                _dashboardController.agreements,
                widget.user.email,
              );              
              final pendingRequests = controller.getPendingRequestsFor(group);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ticket,
                  if (pendingRequests.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _showPendingJoinRequests(group),
                        icon: const Icon(Icons.people_outline),
                        label: Text(
                          'View join requests (${pendingRequests.length})',
                        ),
                      ),
                    ),
                  if (editable.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _busy ? null : () => _editRide(ride, editable),
                        child: Text(ride.listingType == 'OFFER' ? 'Edit offer' : 'Edit request'),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : () => _cancelRide(ride),
                      child: Text(ride.roundTripId == null ? (ride.listingType == 'OFFER' ? 'Cancel offer' : 'Cancel request') : 'Cancel both legs'),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: MemberTapScope(
        onTap: _showProfile,
        child: ListenableBuilder(
          listenable: _dashboardController,
          builder: (context, child) => _buildBody(),
        ),
      ),
    );
  }
}
