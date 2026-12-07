import 'package:flutter/material.dart';

import '../../../../core/models/ride_agreement.dart';
import '../../../../core/theme/app_colors.dart';

import 'member_section.dart';
import 'ticket_parts.dart';
import 'weekday_row.dart';

class RoundTripGroup extends StatelessWidget {
  const RoundTripGroup({
    required this.agreements,
    required this.currentUserId,
  });

  final List<RideAgreement> agreements;
  final String currentUserId;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.repeat,
                  size: 17,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                const Text(
                  'ROUND TRIP',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                    color: AppColors.primary,
                  ),
                ),
                
              ],
            ),
          ),
          for (int i = 0; i < agreements.length; i++) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(child: Divider(color: AppColors.border)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'TWO LEGS · ONE ROUND TRIP',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.7,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: AppColors.border)),
                  ],
                ),
              ),
            TicketCard(
              agreement: agreements[i],
              currentUserId: currentUserId,
            ),
          ],
        ],
      ),
    );
  }
}

class TicketCard extends StatelessWidget {
  const TicketCard({
    required this.agreement,
    required this.currentUserId,
  });

  final RideAgreement agreement;
  final String currentUserId;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final pad = compact ? 12.0 : 16.0;

    final hasDrivers = agreement.drivers.isNotEmpty;
    final hasPassengers = agreement.passengers.isNotEmpty;
    final hasMembers = hasDrivers || hasPassengers;
    final isWaiting = agreement.id == null;

    final memberSections = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasDrivers)
          MemberSection(
            label: agreement.drivers.length > 1 ? 'DRIVERS' : 'DRIVER',
            members: agreement.drivers,
            agreement: agreement,
            currentUserId: currentUserId,
          ),
        if (hasDrivers && hasPassengers) const SizedBox(height: 10),
        if (hasPassengers)
          MemberSection(
            label: agreement.passengers.length > 1
                ? 'PASSENGERS'
                : 'PASSENGER',
            members: agreement.passengers,
            agreement: agreement,
            currentUserId: currentUserId,
          ),
      ],
    );

    final card = Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isWaiting
              ? AppColors.border
              : AppColors.primary.withValues(alpha: 0.5),
          width: isWaiting ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 12, pad, 10),
            child: TicketHeader(agreement: agreement),
          ),
          const TearLine(),
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 12, pad, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      WeekdayRow(activeDays: agreement.daysOfWeek),
                      RideTime(agreement: agreement),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 520;

                    if (!hasMembers) {
                      return Align(
                        alignment: narrow
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: OwnershipLabels(
                          agreement: agreement,
                          alignEnd: !narrow,
                        ),
                      );
                    }

                    // Narrow card (phone): members first, pills underneath,
                    // everything left-aligned.
                    if (narrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          memberSections,
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OwnershipLabels(
                              agreement: agreement,
                              alignEnd: false,
                            ),
                          ),
                        ],
                      );
                    }

                    // Wide card: members on the left, pills on the right.
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: memberSections),
                        const SizedBox(width: 10),
                        OwnershipLabels(agreement: agreement),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (!compact) return card;

    // On phones, shrink all text in the ticket to 90% of whatever the user's
    // own font-size setting is.
    final mediaQuery = MediaQuery.of(context);
    return MediaQuery(
      data: mediaQuery.copyWith(
        textScaler: TextScaler.linear(
          mediaQuery.textScaler.scale(1) * 0.9,
        ),
      ),
      child: card,
    );
  }
}

class TicketHeader extends StatelessWidget {
  const TicketHeader({required this.agreement});

  final RideAgreement agreement;

  @override
  Widget build(BuildContext context) {
    final isUnjoinedOwnListing =
        agreement.createdByCurrentUser &&
        agreement.id == null &&
        !_hasJoiners(agreement);

    String title = 'RIDE ARRANGEMENT';
    IconData icon = Icons.handshake_outlined;

    if (isUnjoinedOwnListing) {
      if (agreement.drivers.isNotEmpty &&
          agreement.passengers.isEmpty) {
        title = 'YOUR RIDE OFFER';
        icon = Icons.event_seat_outlined;
      } else if (agreement.passengers.isNotEmpty &&
          agreement.drivers.isEmpty) {
        title = 'YOUR RIDE REQUEST';
        icon = Icons.hail;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 17,
              color: isUnjoinedOwnListing
                  ? AppColors.textSecondary
                  : AppColors.primary,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            StatusChip(status: agreement.status),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TicketPlace(
                label: 'FROM',
                name: agreement.origin,
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(
                Icons.directions_car_filled_outlined,
                color: AppColors.primary,
                size: 23,
              ),
            ),
            Expanded(
              child: TicketPlace(
                label: 'TO',
                name: agreement.destination,
                alignEnd: true,
              ),
            ),
          ],
        ),
      ],
    );
  }

  bool _hasJoiners(RideAgreement agreement) {
    return agreement.drivers.length + agreement.passengers.length > 1;
  }
}
