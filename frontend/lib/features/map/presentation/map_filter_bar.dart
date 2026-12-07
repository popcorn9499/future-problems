import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../map_controller.dart';
import '../models/map_models.dart';

/// The filter controls above the map. Reads and updates the filters on
/// [controller]; rebuild it when the controller notifies.
class MapFilterBar extends StatefulWidget {
  const MapFilterBar({super.key, required this.controller});

  final CarpoolMapController controller;

  @override
  State<MapFilterBar> createState() => _MapFilterBarState();
}

class _MapFilterBarState extends State<MapFilterBar> {
  final _cityController = TextEditingController();

  CarpoolMapController get _map => widget.controller;

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _pickDaysOfWeek() async {
    final result = await _showDaysOfWeekDialog(
      context,
      initialSelection: _map.filters.daysOfWeek,
    );
    if (result != null) _map.setDaysOfWeek(result);
  }

  /// Opens a 24-hour time picker.
  Future<void> _pickTime({required bool isDeparture}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 30),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    if (isDeparture) {
      _map.setDepartureTime(picked);
    } else {
      _map.setArrivalTime(picked);
    }
  }

  void _clearCity() {
    _cityController.clear();
    _map.clearCity();
  }

  void _clearAll() {
    _cityController.clear();
    _map.clearAllFilters();
  }

  /// e.g. "MON, TUE, THU"
  static String _daysLabel(MapFilters filters) {
    if (filters.daysOfWeek.isEmpty) return 'Days of Week';
    return filters.orderedDaysOfWeek
        .map((day) => day.substring(0, 3))
        .join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final filters = _map.filters;

    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _ListingViewSelector(
                  value: filters.listingView,
                  onChanged: _map.setListingView,
                ),
                if (filters.includesOffers)
                  _LookingForDriversSwitch(
                    value: filters.onlyOffersLookingForDrivers,
                    onChanged: _map.setOnlyOffersLookingForDrivers,
                  ),
              ],
            ),
          ),
          _buildCityField(filters),
          _FilterPickerButton(
            label: _daysLabel(filters),
            icon: Icons.calendar_today,
            selected: filters.daysOfWeek.isNotEmpty,
            onTap: _pickDaysOfWeek,
            onClear: _map.clearDaysOfWeek,
            showDropdownIndicator: true,
          ),
          _RideTypeDropdown(
            value: filters.rideType,
            onChanged: _map.setRideType,
          ),
          if (filters.showsArrivalTime)
            _TimeFilterButton(
              label: 'Arrive at campus by',
              value: filters.arrivalTime,
              onTap: () => _pickTime(isDeparture: false),
              onClear: () => _map.setArrivalTime(null),
            ),
          if (filters.showsDepartureTime)
            _TimeFilterButton(
              label: 'Leave campus at',
              value: filters.departureTime,
              onTap: () => _pickTime(isDeparture: true),
              onClear: () => _map.setDepartureTime(null),
            ),
          if (filters.hasActiveFilters)
            TextButton.icon(
              onPressed: _clearAll,
              icon: const Icon(Icons.filter_alt_off, size: 18),
              label: const Text('Clear Filters'),
            ),
        ],
      ),
    );
  }

  Widget _buildCityField(MapFilters filters) {
    final hasCity = filters.city?.isNotEmpty ?? false;
    return SizedBox(
      width: 170,
      height: _FilterStyle.height,
      child: TextField(
        controller: _cityController,
        style: _FilterStyle.textStyle,
        textAlignVertical: TextAlignVertical.center,
        decoration:
            _FilterStyle.inputDecoration(
              context,
              'City',
              selected: hasCity,
            ).copyWith(
              hintText: 'e.g. Winnipeg',
              suffixIconConstraints: const BoxConstraints(minWidth: 36),
              suffixIcon: hasCity
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: _clearCity,
                    )
                  : null,
            ),
        onSubmitted: _map.submitCity,
        onChanged: _map.updateCity,
      ),
    );
  }
}

/// All rides / Requests / Offers toggle.
class _ListingViewSelector extends StatelessWidget {
  const _ListingViewSelector({required this.value, required this.onChanged});

  final ListingView value;
  final ValueChanged<ListingView> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _FilterStyle.height,
      child: SegmentedButton<ListingView>(
        segments: [
          for (final (view, label) in const [
            (ListingView.all, 'All rides'),
            (ListingView.requests, 'Requests'),
            (ListingView.offers, 'Offers'),
          ])
            ButtonSegment(
              value: view,
              label: SizedBox(
                height: _FilterStyle.height,
                child: Center(widthFactor: 1, child: Text(label)),
              ),
            ),
        ],
        selected: {value},
        showSelectedIcon: false,
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: _FilterStyle.radius),
          ),
          side: WidgetStatePropertyAll(
            BorderSide(color: _FilterStyle.outline(context)),
          ),
          padding: const WidgetStatePropertyAll(_FilterStyle.padding),
          textStyle: const WidgetStatePropertyAll(_FilterStyle.textStyle),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? _FilterStyle.selectedFill(context)
                : null,
          ),
        ),
        onSelectionChanged: (selection) => onChanged(selection.single),
      ),
    );
  }
}

/// Labelled switch: only show offers whose driver is looking for other drivers.
/// The whole row is tappable.
class _LookingForDriversSwitch extends StatelessWidget {
  const _LookingForDriversSwitch({
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        excludeFromSemantics: true,
        onTap: () => onChanged(!value),
        borderRadius: _FilterStyle.radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: SizedBox(
            height: _FilterStyle.height,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Flexible(
                  child: Text(
                    'Looking for other drivers',
                    style: _FilterStyle.textStyle,
                  ),
                ),
                const SizedBox(width: 8),
                Switch(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Any / To campus / From campus / Round trip.
class _RideTypeDropdown extends StatelessWidget {
  const _RideTypeDropdown({required this.value, required this.onChanged});

  /// Raw API value (arriving, departing, roundTrip), or null for any.
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 155,
      height: _FilterStyle.height,
      child: DropdownButtonFormField<String?>(
        // Key forces the field to reset when Clear Filters changes the value
        key: ValueKey('rideType-$value'),
        initialValue: value,
        isDense: true,
        // Fit items to the 155px width instead of overflowing
        isExpanded: true,
        decoration: _FilterStyle.inputDecoration(
          context,
          'Ride Type',
          selected: value != null,
        ),
        style: Theme.of(context).textTheme.bodyMedium
            ?.merge(_FilterStyle.textStyle),
        items: [
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('Any', overflow: TextOverflow.ellipsis),
          ),
          for (final type in MapFilters.rideTypeOptions)
            DropdownMenuItem<String?>(
              value: type,
              child: Text(rideTypeLabel(type), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

/// A filter button that opens a picker. Shows a clear (x) icon once a value
/// is selected.
class _FilterPickerButton extends StatelessWidget {
  const _FilterPickerButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.onClear,
    this.showDropdownIndicator = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onClear;
  final bool showDropdownIndicator;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppColors.primary
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: _FilterStyle.radius,
      child: Container(
        height: _FilterStyle.height,
        padding: _FilterStyle.padding,
        decoration: BoxDecoration(
          color: selected ? _FilterStyle.selectedFill(context) : null,
          border: Border.all(
            color: selected ? AppColors.primary : _FilterStyle.outline(context),
          ),
          borderRadius: _FilterStyle.radius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _FilterStyle.textStyle,
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onClear,
                child: Icon(Icons.close, size: 16, color: color),
              ),
            ] else if (showDropdownIndicator)
              Icon(Icons.arrow_drop_down, size: 20, color: color),
          ],
        ),
      ),
    );
  }
}

/// A [_FilterPickerButton] for a time, e.g. "Leave campus at · 8:30 AM".
class _TimeFilterButton extends StatelessWidget {
  const _TimeFilterButton({
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
  });

  final String label;
  final TimeOfDay? value;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final time = value;
    return _FilterPickerButton(
      label: time != null ? '$label · ${time.format(context)}' : label,
      icon: Icons.access_time,
      selected: time != null,
      onTap: onTap,
      onClear: onClear,
    );
  }
}

/// Multi-select dialog for days of the week. Completes with the chosen days,
/// or null if the user cancelled.
Future<List<String>?> _showDaysOfWeekDialog(
  BuildContext context, {
  required List<String> initialSelection,
}) {
  final selected = List<String>.from(initialSelection);

  return showDialog<List<String>>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) {
        return AlertDialog(
          title: const Text('Select Days of the Week'),
          content: SizedBox(
            width: 280,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final day in MapFilters.daysOfWeekOptions)
                  CheckboxListTile(
                    dense: true,
                    title: Text(day[0] + day.substring(1).toLowerCase()),
                    value: selected.contains(day),
                    onChanged: (checked) {
                      setDialogState(() {
                        if (checked == true) {
                          selected.add(day);
                        } else {
                          selected.remove(day);
                        }
                      });
                    },
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => setDialogState(selected.clear),
              child: const Text('Clear'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, selected),
              child: const Text('Apply'),
            ),
          ],
        );
      },
    ),
  );
}

/// Shared sizing and styling so every map filter control lines up.
abstract final class _FilterStyle {
  static const double height = 44;
  static const BorderRadius radius = BorderRadius.all(Radius.circular(8));
  static const EdgeInsets padding = EdgeInsets.symmetric(horizontal: 12);
  static const TextStyle textStyle = TextStyle(fontSize: 14);

  static Color selectedFill(BuildContext context) =>
      Theme.of(context).colorScheme.secondaryContainer;

  static Color outline(BuildContext context) =>
      Theme.of(context).colorScheme.outline;

  /// Outlined decoration for text fields and dropdowns; filled when [selected].
  static InputDecoration inputDecoration(
    BuildContext context,
    String label, {
    bool selected = false,
  }) {
    final border = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: outline(context)),
    );
    const selectedBorder = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: AppColors.primary),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: textStyle,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      border: border,
      enabledBorder: selected ? selectedBorder : border,
      focusedBorder: selectedBorder,
      filled: selected,
      fillColor: selectedFill(context),
    );
  }
}
