import 'package:flutter/material.dart';

import '../../../../core/models/ride_agreement.dart';
import '../../../../core/models/user_profile.dart';
import '../../../../core/services/session_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/avatar_color_option.dart';

import 'member_tap_scope.dart';

// A widget that displays a section of members (drivers or passengers) in a ride agreement.
class MemberSection extends StatelessWidget {
  const MemberSection({
    required this.label,
    required this.members,
    required this.agreement,
    required this.currentUserId,
  });

  final String label;
  final List<AgreementMember> members;
  final RideAgreement agreement;
  final String currentUserId;

  @override
  Widget build(BuildContext context) {
    if (members.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final member in members)
              MemberChip(
                member: member,
                agreement: agreement,
                isCurrentUser: member.id == currentUserId,
              ),
          ],
        ),
      ],
    );
  }
}

class MemberChip extends StatelessWidget {
  const MemberChip({
    required this.member,
    required this.agreement,
    required this.isCurrentUser,
  });

  final AgreementMember member;
  final RideAgreement agreement;
  final bool isCurrentUser;

  @override
  Widget build(BuildContext context) {
    final onTap = MemberTapScope.maybeOf(context);

    final chip = Container(
      padding: const EdgeInsets.fromLTRB(5, 5, 10, 5),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: isCurrentUser ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<UserProfile?>(
            valueListenable: SessionService.profileNotifier,
            builder: (context, profile, _) {
              final avatarColor = isCurrentUser ? profile?.avatarColor : null;
              return CircleAvatar(
                radius: 13,
                backgroundColor: isCurrentUser
                    ? AvatarColorOption.getBackgroundColor(avatarColor)
                    : AppColors.primary,
                child: Text(
                  member.initials,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isCurrentUser
                        ? AvatarColorOption.getTextColor(avatarColor)
                        : Colors.white,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 7),
          ValueListenableBuilder<UserProfile?>(
            valueListenable: SessionService.profileNotifier,
            builder: (context, profile, _) {
              final fullName = isCurrentUser && profile != null
                  ? '${profile.firstName} ${profile.lastName ?? ''}'.trim()
                  : member.fullName;
              return Text(
                fullName,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isCurrentUser
                      ? AppColors.primary
                      : AppColors.textPrimary,
                ),
              );
            },
          ),
          if (isCurrentUser) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'YOU',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return chip;

    return Semantics(
      button: true,
      label: 'View ${member.fullName}\'s profile',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(member, agreement),
          child: chip,
        ),
      ),
    );
  }
}
