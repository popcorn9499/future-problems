import 'package:flutter/material.dart';

import '../../../../core/models/ride_agreement.dart';
import '../../../../core/theme/app_colors.dart';

//individual pieces the ticket is built from
// ownerships labels, ride time and location, status chip, dotted tear line
class OwnershipLabels extends StatelessWidget {
  const OwnershipLabels({
    required this.agreement,
    this.alignEnd = true,
  });

  final RideAgreement agreement;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final isUnjoinedOwnListing =
        agreement.createdByCurrentUser &&
        agreement.id == null &&
        agreement.status.toUpperCase() != 'CANCELLED' &&
        agreement.drivers.length + agreement.passengers.length <= 1;

    return Wrap(
      alignment: alignEnd ? WrapAlignment.end : WrapAlignment.start,
      spacing: 7,
      runSpacing: 5,
      children: [
        LabelPill(
          label: agreement.createdByCurrentUser
              ? 'CREATED BY YOU'
              : 'JOINED',
          icon: agreement.createdByCurrentUser
              ? Icons.person_outline
              : Icons.group_outlined,
          isPrimary: agreement.createdByCurrentUser,
        ),
        if (isUnjoinedOwnListing)
          const LabelPill(
            label: 'WAITING FOR OTHERS',
            icon: Icons.hourglass_empty,
            isPrimary: false,
          ),
      ],
    );
  }
}

class LabelPill extends StatelessWidget {
  const LabelPill({
    required this.label,
    required this.icon,
    required this.isPrimary,
  });

  final String label;
  final IconData icon;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final color =
        isPrimary ? AppColors.primary : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.35,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class RideTime extends StatelessWidget {
  const RideTime({required this.agreement});

  final RideAgreement agreement;

  @override
  Widget build(BuildContext context) {
    final label = agreement.rideType == 'ARRIVAL'
        ? 'Arrive at campus by'
        : 'Leave campus at';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.schedule,
              color: AppColors.primary,
              size: 17,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          agreement.rideTimeLabel,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class TicketPlace extends StatelessWidget {
  const TicketPlace({
    required this.label,
    required this.name,
    this.alignEnd = false,
  });

  final String label;
  final String name;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          name,
          textAlign: alignEnd ? TextAlign.end : TextAlign.start,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = status.toUpperCase();

    final color = switch (normalizedStatus) {
      'OPEN' => const Color.fromARGB(255, 87, 150, 71),
      'FULL' => AppColors.primary,
      'ARCHIVED' => AppColors.textSecondary,
      _ => AppColors.textSecondary,
    };

    final label = status.isEmpty
        ? ''
        : status[0].toUpperCase() + status.substring(1).toLowerCase();

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.35),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class TearLine extends StatelessWidget {
  const TearLine();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const TicketNotch(isLeft: true),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final dashCount = (constraints.maxWidth / 10).floor();

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  dashCount,
                  (_) => Container(
                    width: 5,
                    height: 1.5,
                    color: AppColors.border,
                  ),
                ),
              );
            },
          ),
        ),
        const TicketNotch(isLeft: false),
      ],
    );
  }
}

class TicketNotch extends StatelessWidget {
  const TicketNotch({required this.isLeft});

  final bool isLeft;

  @override
  Widget build(BuildContext context) {
    const radius = Radius.circular(10);

    return SizedBox(
      width: 10,
      height: 20,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: isLeft
              ? const BorderRadius.only(
                  topRight: radius,
                  bottomRight: radius,
                )
              : const BorderRadius.only(
                  topLeft: radius,
                  bottomLeft: radius,
                ),
        ),
      ),
    );
  }
}
