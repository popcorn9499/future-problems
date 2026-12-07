import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

const List<(String, String)> weekdays = [
  ('MONDAY', 'M'),
  ('TUESDAY', 'T'),
  ('WEDNESDAY', 'W'),
  ('THURSDAY', 'T'),
  ('FRIDAY', 'F'),
];

List<(String, String)> visibleDays(Iterable<String> savedDays) => [
  ...weekdays,
  if (savedDays.contains('SATURDAY')) ('SATURDAY', 'Sa'),
  if (savedDays.contains('SUNDAY')) ('SUNDAY', 'Su'),
];

// the monday-friday circles on a ticket
class WeekdayRow extends StatelessWidget {
  const WeekdayRow({required this.activeDays});

  final List<String> activeDays;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;

    return Wrap(
      children: [
        for (final (day, letter) in visibleDays(activeDays))
          Padding(
            padding: EdgeInsets.only(right: compact ? 5 : 7),
            child: DayCircle(
              letter: letter,
              active: activeDays.contains(day),
              size: compact ? 28 : 32,
            ),
          ),
      ],
    );
  }
}

class DayCircle extends StatelessWidget {
  const DayCircle({
    required this.letter,
    required this.active,
    this.size = 32,
  });

  final String letter;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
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
          fontSize: size < 32 ? 12 : 13,
          fontWeight: FontWeight.w600,
          color: active ? Colors.white : AppColors.textSecondary,
        ),
      ),
    );
  }
}
