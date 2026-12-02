import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart' as uuid;

import '../../../core/models/ride_agreement.dart';
import '../../profile/profile_controller.dart' show extractErrorCode;
import '../dashboard_controller.dart';
import '../dashboard_service.dart' show PassengerReportDates;

class PassengerReportDialog extends StatefulWidget {
  const PassengerReportDialog({
    super.key,
    required this.agreement,
    required this.passenger,
    required this.controller,
  });

  final RideAgreement agreement;
  final AgreementMember passenger;
  final DashboardController controller;

  @override
  State<PassengerReportDialog> createState() => _PassengerReportDialogState();
}

class _PassengerReportDialogState extends State<PassengerReportDialog> {
  static const _weekdays = [
    'MONDAY',
    'TUESDAY',
    'WEDNESDAY',
    'THURSDAY',
    'FRIDAY',
    'SATURDAY',
    'SUNDAY',
  ];
  static const _reasons = {
    'NO_SHOW': 'No-show',
    'INAPPROPRIATE_BEHAVIOR': 'Inappropriate behavior',
    'OTHER': 'Other',
  };

  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  late Future<PassengerReportDates?> _dates;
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

  Future<PassengerReportDates?> _loadDates() async {
    final agreementId = widget.agreement.id;
    if (agreementId == null) return null;
    return widget.controller.getReportDates(
      agreementId: agreementId,
      listingId: widget.agreement.listingId,
      passengerEmail: widget.passenger.id,
    );
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _chooseDate(PassengerReportDates dates) async {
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
      await widget.controller.reportPassenger(widget.agreement.id!, (
        passengerEmail: widget.passenger.id,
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
          404 => 'This ride is unavailable for reporting this passenger.',
          409 => 'The report details changed. Close this form and start a new report.',
          _ => 'Could not confirm submission. Please try again.',
        };
      });
    }
  }

  Widget _dateField(
    BuildContext context,
    AsyncSnapshot<PassengerReportDates?> snapshot,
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
        return const Text(
          'This ride is unavailable for reporting this passenger.',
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
      return const Text('There are no eligible ride dates for this passenger.');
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
    final passengerName = widget.passenger.fullName;
    final ready =
        _reason != null && _date != null && _confirmed && ride.id != null;
    final timeLabel = ride.rideType == 'DEPARTURE' ? 'Departs' : 'Arrives';
    return PopScope(
      canPop: !_sending,
      child: AlertDialog(
        title: Text(
          passengerName.isEmpty ? 'Report passenger' : 'Report $passengerName',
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
                FutureBuilder<PassengerReportDates?>(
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
                  minLines: 2,
                  maxLines: 4,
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
                  title: const Text(
                    'I confirm the ride took place or this passenger did not show up.',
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
