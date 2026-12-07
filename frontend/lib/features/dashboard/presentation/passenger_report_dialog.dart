import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart' as uuid;

import '../../../core/models/ride_agreement.dart';
import '../../profile/profile_controller.dart' show extractErrorCode;
import '../dashboard_controller.dart';
import '../dashboard_service.dart' show RideReportDates, RideReportTarget;

class RideReportDialog extends StatefulWidget {
  const RideReportDialog({
    super.key,
    required this.agreement,
    required this.target,
    required this.reportedName,
    required this.controller,
  });

  final RideAgreement agreement;
  final RideReportTarget target;
  final String reportedName;
  final DashboardController controller;

  @override
  State<RideReportDialog> createState() => _RideReportDialogState();
}

class _RideReportDialogState extends State<RideReportDialog> {
  static const _weekdays = [
    'MONDAY',
    'TUESDAY',
    'WEDNESDAY',
    'THURSDAY',
    'FRIDAY',
    'SATURDAY',
    'SUNDAY',
  ];
  Map<String, String> get _reasons => {
    'NO_SHOW': 'No-show',
    if (widget.target.isDriver) 'UNSAFE_DRIVING': 'Unsafe driving',
    'INAPPROPRIATE_BEHAVIOR': 'Inappropriate behavior',
    'OTHER': 'Other',
  };

  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  late Future<RideReportDates?> _dates;
  DateTime? _date;
  String? _reason;
  bool _confirmed = false;
  bool _sending = false;
  String? _error;
  ({DateTime date, String reason, String description})? _previous;
  late String _requestId;

  @override
  void initState() {
    super.initState();
    _dates = _loadDates();
  }

  Future<RideReportDates?> _loadDates() async {
    final agreementId = widget.agreement.id;
    if (agreementId == null) return null;
    return widget.controller.getReportDates(
      agreementId: agreementId,
      listingId: widget.agreement.listingId,
      target: widget.target,
    );
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _chooseDate(RideReportDates dates) async {
    final picked = await showDatePicker(
      context: context,
      helpText: 'Choose ride date',
      initialDate: _date ?? dates.lastDate,
      firstDate: dates.firstDate,
      lastDate: dates.lastDate,
      selectableDayPredicate: (date) =>
          dates.weekdays.contains(_weekdays[date.weekday - 1]),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    if (_sending || !_form.currentState!.validate()) return;
    final draft = (
      date: _date!,
      reason: _reason!,
      description: _description.text.trim(),
    );
    if (_previous != draft) {
      _requestId = const uuid.Uuid().v4();
      _previous = draft;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.controller.submitRideReport(widget.agreement.id!, (
        target: widget.target,
        listingId: widget.agreement.listingId,
        rideDate: draft.date,
        category: draft.reason,
        description: draft.description,
        requestId: _requestId,
        incidentConfirmed: _confirmed,
      ));
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        final status = extractErrorCode(error);
        if (status == 400 || status == 404) {
          _date = null;
          _dates = _loadDates();
        }
        _error = switch (status) {
          400 => 'Choose a scheduled ride that has already taken place and that you both joined.',
          401 => 'Your session expired. Sign in again to submit your report.',
          404 => 'This ride is unavailable for reporting this ${widget.target.role}.',
          409 => 'The report details changed. Close this form and start a new report.',
          _ => 'Could not confirm submission. Please try again.',
        };
      });
    }
  }

  Widget _dateField(
    BuildContext context,
    AsyncSnapshot<RideReportDates?> snapshot,
  ) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const LinearProgressIndicator(
        semanticsLabel: 'Loading ride dates',
      );
    }
    if (snapshot.hasError) {
      final status = extractErrorCode(snapshot.error!);
      if (status == 401) return const Text('Sign in again to load ride dates.');
      if (status == 404) {
        return Text(
          'This ride is unavailable for reporting this ${widget.target.role}.',
        );
      }
      return TextButton.icon(
        onPressed: () => setState(() {
          _dates = _loadDates();
        }),
        icon: const Icon(Icons.refresh),
        label: const Text('Could not load ride dates. Tap to retry.'),
      );
    }
    final dates = snapshot.data;
    if (dates == null) {
      return Text('There are no eligible ride dates for this ${widget.target.role}.');
    }
    final date = _date;
    return OutlinedButton.icon(
      onPressed: _sending ? null : () => _chooseDate(dates),
      icon: const Icon(Icons.calendar_today_outlined),
      label: Text(
        date == null
            ? 'Choose ride date'
            : MaterialLocalizations.of(context).formatMediumDate(date),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ride = widget.agreement;
    final name = widget.reportedName.trim();
    final ready =
        _reason != null && _date != null && _confirmed && ride.id != null;
    final timeLabel = ride.rideType == 'DEPARTURE' ? 'Departs' : 'Arrives';
    return PopScope(
      canPop: !_sending,
      child: AlertDialog(
        title: Text(
          name.isEmpty ? 'Report ${widget.target.role}' : 'Report $name',
        ),
        scrollable: true,
        content: SizedBox(
          width: 380,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${ride.origin} to ${ride.destination}'),
                if (ride.rideTimeLabel.isNotEmpty)
                  Text('$timeLabel at ${ride.rideTimeLabel}'),
                const SizedBox(height: 8),
                FutureBuilder<RideReportDates?>(
                  future: _dates,
                  builder: _dateField,
                ),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: [
                    for (final reason in _reasons.entries)
                      DropdownMenuItem(
                        value: reason.key,
                        child: Text(reason.value),
                      ),
                  ],
                  onChanged: _sending
                      ? null
                      : (value) => setState(() => _reason = value),
                ),
                TextFormField(
                  controller: _description,
                  enabled: !_sending,
                  minLines: 1,
                  maxLines: null,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                  ),
                  validator: (value) => (value ?? '').trim().runes.length > 1000
                      ? 'Use 1,000 characters or fewer.'
                      : null,
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _confirmed,
                  title: Text(
                    'I confirm the ride took place or this ${widget.target.role} did not show up.',
                  ),
                  onChanged: _sending
                      ? null
                      : (value) => setState(() => _confirmed = value == true),
                ),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _sending ? null : () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: ready && !_sending ? _submit : null,
            child: Text(_sending ? 'Submitting...' : 'Submit report'),
          ),
        ],
      ),
    );
  }
}
