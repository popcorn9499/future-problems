import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart' as uuid;

import '../messaging_controller.dart';
import '../models/conversation.dart';
import '../models/report_ride.dart';

typedef _ReportDraft = ({
  String category,
  String description,
  int? agreementId,
});

class ReportUserDialog extends StatefulWidget {
  const ReportUserDialog({
    super.key,
    required this.conversation,
    required this.controller,
  });

  final Conversation conversation;
  final MessagingController controller;

  @override
  State<ReportUserDialog> createState() => _ReportUserDialogState();
}

class _ReportUserDialogState extends State<ReportUserDialog> {
  static const categories = {
    'HARASSMENT': 'Harassment',
    'UNSAFE_BEHAVIOR': 'Unsafe behavior',
    'SPAM': 'Spam',
    'OTHER': 'Other',
  };

  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  late Future<List<ReportRide>> _rides;
  String? _category;
  int? _agreementId;
  bool _submitting = false;
  String? _submitError;
  _ReportDraft? _previousSubmission;
  late String _requestId;

  @override
  void initState() {
    super.initState();
    _rides = _loadRides();
  }

  Future<List<ReportRide>> _loadRides() =>
      widget.controller.getReportRides(widget.conversation.conversationId);

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    final draft = (
      category: _category!,
      description: _description.text.trim(),
      agreementId: _agreementId,
    );
    if (_previousSubmission != draft) {
      _requestId = const uuid.Uuid().v4();
      _previousSubmission = draft;
    }
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      await widget.controller.submitReport(
        conversationId: widget.conversation.conversationId,
        category: draft.category,
        description: draft.description,
        agreementId: draft.agreementId,
        requestId: _requestId,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = 'Could not confirm submission. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.conversation.participant.displayName;
    return FutureBuilder<List<ReportRide>>(
      future: _rides,
      builder: (context, snapshot) {
        final rides = snapshot.data ?? const <ReportRide>[];
        return PopScope(
          canPop: !_submitting,
          child: AlertDialog(
            scrollable: true,
            title: Text(name.isEmpty ? 'Report user' : 'Report $name'),
            content: SizedBox(
              width: 380,
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final category in categories.entries)
                          DropdownMenuItem(
                            value: category.key,
                            child: Text(category.value),
                          ),
                      ],
                      onChanged: _submitting
                          ? null
                          : (value) => _category = value,
                      validator: (value) =>
                          value == null ? 'Choose a category.' : null,
                    ),
                    TextFormField(
                      controller: _description,
                      enabled: !_submitting,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        labelText: 'Description (optional)',
                      ),
                      validator: (value) {
                        final description = value?.trim() ?? '';
                        if (description.runes.length > 1000) {
                          return 'Use 1,000 characters or fewer.';
                        }
                        return null;
                      },
                    ),
                    if (snapshot.connectionState != ConnectionState.done)
                      const LinearProgressIndicator(
                        semanticsLabel: 'Loading related rides',
                      )
                    else if (snapshot.hasError)
                      TextButton.icon(
                        onPressed: _submitting
                            ? null
                            : () => setState(() => _rides = _loadRides()),
                        icon: const Icon(Icons.refresh),
                        label: const Text(
                          'Could not load rides. Tap to retry or submit without a ride.',
                        ),
                      )
                    else if (rides.isNotEmpty)
                      DropdownButtonFormField<int?>(
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Related ride (optional)',
                        ),
                        hint: const Text('Conversation only'),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Conversation only'),
                          ),
                          for (final ride in rides)
                            DropdownMenuItem<int?>(
                              value: ride.agreementId,
                              child: Text(
                                ride.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _submitting
                            ? null
                            : (value) => _agreementId = value,
                      ),
                    if (_submitError != null)
                      Text(
                        _submitError!,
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
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? 'Submitting...' : 'Submit report'),
              ),
            ],
          ),
        );
      },
    );
  }
}
