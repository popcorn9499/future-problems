import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../dashboard_controller.dart';

import 'weekday_row.dart';

class KindFilter extends StatelessWidget {
  const KindFilter({required this.selected, required this.onChanged});

  final TicketFilter selected;
  final ValueChanged<TicketFilter> onChanged;

  static const _options = <(TicketFilter, String)>[
    (TicketFilter.all, 'All'),
    (TicketFilter.agreements, 'Arrangements'),
    (TicketFilter.waitingOffers, 'Seeking riders'),
    (TicketFilter.waitingRequests, 'Seeking a driver'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SHOW',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, label) in _options)
              ChoiceChip(
                label: Text(label),
                selected: selected == value,
                onSelected: (_) => onChanged(value),
              ),
          ],
        ),
      ],
    );
  }
}

class DayFilter extends StatelessWidget {
  const DayFilter({
    required this.savedDays,
    required this.selectedDays,
    required this.onDaySelected,
    required this.onClear,
  });

  final Iterable<String> savedDays;
  final Set<String> selectedDays;
  final ValueChanged<String> onDaySelected;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final allSelected = selectedDays.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'FILTER BY DAY',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              label: const Text('All'),
              selected: allSelected,
              onSelected: (_) => onClear(),
            ),
            for (final (day, _) in visibleDays([...savedDays, ...selectedDays]))
              FilterChip(
                label: Text(
                  day[0] + day.substring(1).toLowerCase(),
                ),
                selected: selectedDays.contains(day),
                onSelected: (_) => onDaySelected(day),
              ),
          ],
        ),
      ],
    );
  }
}
