import 'package:flutter/material.dart';

import '../../../../core/models/ride_agreement.dart';

typedef MemberTap = void Function(AgreementMember member, RideAgreement agreement);

//inherited widget that passes the page's 'member tapped/
//callback down to the chips
//lets the page open a profile without threading the callback through every widget
class MemberTapScope extends InheritedWidget {
  const MemberTapScope({required this.onTap, required super.child});

  final MemberTap onTap;

  static MemberTap? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MemberTapScope>()?.onTap;

  @override
  bool updateShouldNotify(MemberTapScope oldWidget) =>
      onTap != oldWidget.onTap;
}
