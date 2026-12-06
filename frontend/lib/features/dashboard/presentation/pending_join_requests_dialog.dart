
import 'package:flutter/material.dart';

import '../../../core/models/ride_agreement.dart';
import '../../../core/theme/app_colors.dart';
import '../dashboard_controller.dart';
import '../../join_rides/join_request_service.dart';
import 'dart:async';

class PendingJoinRequestsDialog extends StatefulWidget {
  const PendingJoinRequestsDialog({
    super.key,
    required this.controller,
    required this.agreements,
  });

  final DashboardController controller;
  final List<RideAgreement> agreements;

  @override
  State<PendingJoinRequestsDialog> createState() =>
      _PendingJoinRequestsDialogState();
}

class _PendingJoinRequestsDialogState
    extends State<PendingJoinRequestsDialog> {
  int? _processingJoinId;
  String? _actionError;

  Future<void> _reviewRequest(int joinId, bool accept) async {
    setState(() {
      _processingJoinId = joinId;
      _actionError = null;
    });

    try {
      if (accept) {
        await widget.controller.acceptJoinRequest(joinId);
      } else {
        await widget.controller.rejectJoinRequest(joinId);
      }
    } catch (e) {
        if (!mounted) return;

        // A 409 means the list on screen is out of date (ride full, request
        // already handled), so refresh it as well as explaining why.
        if (e is JoinRequestException && e.statusCode == 409) {
          unawaited(widget.controller.loadPendingJoinRequests());
        }

        setState(() => _actionError = _errorMessage(e, accept));
    } finally {
      if (mounted) {
        setState(() => _processingJoinId = null);
      }
    }
  }

    String _errorMessage(Object error, bool accept) {
    if (error is JoinRequestException) {
      switch (error.code) {
        case 'POSTING_FULL':
          return 'There are no seats left on this ride. '
              'You can decline the remaining requests.';
        case 'POSTING_CLOSED':
          return 'This posting is no longer open.';
        case 'JOIN_REQUEST_NOT_PENDING':
          return 'This request has already been handled.';
        case 'JOIN_REQUEST_NOT_FOUND':
        case 'POSTING_NOT_FOUND':
          return 'This request no longer exists.';
      }
    }
    return 'Unable to ${accept ? 'accept' : 'decline'} this request. '
        'Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pending join requests'),
      content: SizedBox(
        width: 460,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, child) {
            final requests = widget.controller.getPendingRequestsFor(
              widget.agreements,
            );

            if (widget.controller.isLoadingPendingJoinRequests &&
                requests.isEmpty) {
              return const SizedBox(
                height: 120,
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              );
            }

                        if (requests.isEmpty) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_actionError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _actionError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                  const SizedBox(
                    height: 120,
                    child: Center(
                      child: Text(
                        'There are no pending join requests for this ride.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              );
            }

            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_actionError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _actionError!,
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: requests.length,
                      separatorBuilder: (_, _) => const Divider(height: 20),
                      itemBuilder: (context, index) {
                        final request = requests[index];
                        final isProcessing =
                            _processingJoinId == request.joinId;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  radius: 19,
                                  child: Icon(Icons.person_outline),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        request.displayName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        request.role.toLowerCase(),
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _processingJoinId != null
                                        ? null
                                        : () => _reviewRequest(
                                              request.joinId,
                                              false,
                                            ),
                                    child: const Text('Decline'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: _processingJoinId != null
                                        ? null
                                        : () => _reviewRequest(
                                              request.joinId,
                                              true,
                                            ),
                                    child: isProcessing
                                        ? const SizedBox(
                                            height: 18,
                                            width: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text('Accept'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
