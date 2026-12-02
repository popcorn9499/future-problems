import 'package:flutter/material.dart';

import '../../../core/models/user_review.dart';
import '../../../core/models/ride_agreement.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/avatar_color_option.dart';
import '../../../core/widgets/user_avatar.dart';
import '../profile_controller.dart' show extractErrorCode;
import '../profile_service.dart';
import '../../messages/messaging_controller.dart';
import '../../messages/messaging_service.dart';
import '../../messages/presentation/chat_page.dart';
import 'user_rating_view.dart';

Future<void> showProfilePopup(
  BuildContext context, {
  required AgreementMember member,
  required String currentUserId,
  ProfileService? service,
  MessagingService? messagingService,
  WidgetBuilder? passengerReportBuilder,
}) {
  final popup = _ProfilePopup(
    member: member,
    currentUserId: currentUserId,
    service: service ?? ProfileService(),
    messagingService: messagingService ?? MessagingService(),
    passengerReportBuilder: passengerReportBuilder,
  );

  if (MediaQuery.sizeOf(context).width < 600) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      builder: (_) => popup,
    );
  }

  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: popup,
      ),
    ),
  );
}

class _ProfilePopup extends StatefulWidget {
  const _ProfilePopup({
    required this.member,
    required this.currentUserId,
    required this.service,
    required this.messagingService,
    required this.passengerReportBuilder,
  });

  final AgreementMember member;
  final String currentUserId;
  final ProfileService service;
  final MessagingService messagingService;
  final WidgetBuilder? passengerReportBuilder;

  @override
  State<_ProfilePopup> createState() => _ProfilePopupState();
}

class _ProfilePopupState extends State<_ProfilePopup> {
  static const _bandHeight = 88.0;
  static const _avatarRadius = 40.0;
  static const _ringWidth = 3.0;

  late Future<UserProfile> _profile;
  late Future<UserReviewSummary> _reviews;
  bool _isOpeningChat = false;
  bool _isSubmittingReview = false;
  String? _chatError;
  String? _reviewError;

  bool get _canMessage =>
      widget.member.id.trim().isNotEmpty &&
      widget.member.id.trim().toLowerCase() !=
          widget.currentUserId.trim().toLowerCase();

  Future<void> _openChat() async {
    if (_isOpeningChat || !_canMessage) return;

    setState(() {
      _isOpeningChat = true;
      _chatError = null;
    });

    final navigator = Navigator.of(context);
    try {
      final conversation = await widget.messagingService.startConversation(
        widget.member.id,
      );
      if (!mounted) return;

      // Close the profile dialog/bottom sheet before opening the chat.
      navigator.pop();
      final controller = MessagingController(
        messagingService: widget.messagingService,
      );
      try {
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => ChatPage(
              conversation: conversation,
              currentUserId: widget.currentUserId,
              controller: controller,
            ),
          ),
        );
      } finally {
        controller.dispose();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isOpeningChat = false;
        _chatError = 'Could not open the chat. Try again.';
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _profile = widget.service.getProfile(userId: widget.member.id);
    _reviews = widget.service.getUserReviews(userId: widget.member.id);
  }

  void _retry() {
    setState(() {
      _profile = widget.service.getProfile(userId: widget.member.id);
    });
  }

  Future<void> _retryReviews() async {
    setState(() {
      _reviewError = null;
      _reviews = widget.service.getUserReviews(userId: widget.member.id);
    });
  }

  Future<void> _showComments(UserReviewSummary summary) {
    return showUserReviewsSheet(context, summary: summary);
  }

  Future<void> _writeReview(UserReviewSummary summary) async {
    final draft = await showDialog<_ReviewDraft>(
      context: context,
      builder: (_) => _ReviewDialog(
        hasReviewed: summary.hasReviewed,
        initialRating: summary.currentUserRating,
        initialComment: summary.currentUserComment,
        passengerReportBuilder: widget.passengerReportBuilder,
      ),
    );
    if (draft == null || !mounted) return;

    setState(() {
      _isSubmittingReview = true;
      _reviewError = null;
    });
    try {
      await widget.service.submitUserReview(
        userId: widget.member.id,
        rating: draft.rating,
        comment: draft.comment,
      );
      if (!mounted) return;
      setState(() {
        _reviews = widget.service.getUserReviews(userId: widget.member.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review saved successfully.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _reviewError = 'Could not save your review. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _isSubmittingReview = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: FutureBuilder<UserProfile>(
          future: _profile,
          builder: (context, snapshot) {
            final profile = snapshot.data;
            final tint = AvatarColorOption.getBackgroundColor(
              profile?.avatarColor,
            );
            final name = profile == null
                ? widget.member.fullName
                : [
                    profile.firstName,
                    profile.lastName ?? '',
                  ].where((part) => part.trim().isNotEmpty).join(' ');

            // Half of the avatar (plus its ring) hangs below the colour band.
            const overlap = _avatarRadius + _ringWidth;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      height: _bandHeight,
                      color: tint.withValues(alpha: 0.6),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -overlap,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(_ringWidth),
                          decoration: const BoxDecoration(
                            color: AppColors.surface,
                            shape: BoxShape.circle,
                          ),
                          child: UserAvatar(
                            firstName: widget.member.firstName,
                            lastName: widget.member.lastName,
                            radius: _avatarRadius,
                            backgroundColor: tint,
                            textColor: AvatarColorOption.getTextColor(
                              profile?.avatarColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: overlap + 12),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (snapshot.connectionState != ConnectionState.done)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      else if (snapshot.hasError)
                        _ErrorBlock(error: snapshot.error!, onRetry: _retry)
                      else
                        _Details(profile: profile!),
                      const SizedBox(height: 14),
                      FutureBuilder<UserReviewSummary>(
                        future: _reviews,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return _ReviewLoadError(onRetry: _retryReviews);
                          }
                          if (!snapshot.hasData) {
                            return const Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            );
                          }
                          return _RatingSection(
                            summary: snapshot.data!,
                            isSubmitting: _isSubmittingReview,
                            error: _reviewError,
                            onTapRating: () => _showComments(snapshot.data!),
                            onReview: () => _writeReview(snapshot.data!),
                          );
                        },
                      ),
                      if (widget.passengerReportBuilder case final builder?)
                        _PassengerReportAction(builder: builder),
                      if (_canMessage) ...[
                        const SizedBox(height: 24),
                        if (_chatError != null) ...[
                          Text(
                            _chatError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.error),
                          ),
                          const SizedBox(height: 8),
                        ],
                        FilledButton.icon(
                          onPressed: _isOpeningChat ? null : _openChat,
                          icon: _isOpeningChat
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.chat_bubble_outline),
                          label: Text(
                            _isOpeningChat ? 'Opening chat…' : 'Message',
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Close'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.profile});

  final UserProfile profile;

  bool _has(String? value) => value != null && value.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final hasPronouns = _has(profile.pronouns);
    final hasAge = profile.age != null;
    final hasAbout = _has(profile.description);

    if (!hasPronouns && !hasAge && !hasAbout) {
      return const Text(
        "This user hasn't added any profile details yet.",
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasPronouns || hasAge)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (hasPronouns)
                _InfoPill(icon: Icons.person_outline, label: profile.pronouns!),
              if (hasAge)
                _InfoPill(
                  icon: Icons.cake_outlined,
                  label: 'Age ${profile.age}',
                ),
            ],
          ),
        if (hasAbout) ...[
          if (hasPronouns || hasAge) const SizedBox(height: 18),
          const Text(
            'ABOUT ME',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          _QuoteBlock(text: profile.description!),
        ],
      ],
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuoteBlock extends StatelessWidget {
  const _QuoteBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.format_quote,
            size: 22,
            color: AppColors.primary.withValues(alpha: 0.5),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RatingSection extends StatelessWidget {
  const _RatingSection({
    required this.summary,
    required this.isSubmitting,
    required this.error,
    required this.onTapRating,
    required this.onReview,
  });

  final UserReviewSummary summary;
  final bool isSubmitting;
  final String? error;
  final VoidCallback onTapRating;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'RIDER RATING',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        UserRatingStars(summary: summary, onTap: onTapRating),
        if (summary.canReview) ...[
          const SizedBox(height: 2),
          Center(
            child: Semantics(
              key: const Key('review-action'),
              button: true,
              child: InkWell(
                onTap: isSubmitting ? null : onReview,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: DefaultTextStyle(
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                    child: isSubmitting
                        ? const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 6),
                              Text('Saving review…'),
                            ],
                          )
                        : Text(
                            summary.hasReviewed
                                ? 'Update your review'
                                : 'Leave a review',
                          ),
                  ),
                ),
              ),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ],
        ],
      ],
    );
  }
}

class _ReviewLoadError extends StatelessWidget {
  const _ReviewLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onRetry,
    icon: const Icon(Icons.refresh),
    label: const Text('Could not load ratings. Try again.'),
  );
}

class _PassengerReportAction extends StatefulWidget {
  const _PassengerReportAction({required this.builder});

  final WidgetBuilder builder;

  @override
  State<_PassengerReportAction> createState() => _PassengerReportActionState();
}

class _PassengerReportActionState extends State<_PassengerReportAction> {
  bool _submitted = false;

  Future<void> _open() async {
    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: widget.builder,
    );
    if (mounted && submitted == true) {
      setState(() => _submitted = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextButton.icon(
          onPressed: _open,
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Report passenger'),
        ),
        if (_submitted)
          Semantics(liveRegion: true, child: const Text('Report submitted.')),
      ],
    );
  }
}

class _ReviewDraft {
  const _ReviewDraft({required this.rating, required this.comment});

  final int rating;
  final String? comment;
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({
    required this.hasReviewed,
    required this.initialRating,
    required this.initialComment,
    required this.passengerReportBuilder,
  });

  final bool hasReviewed;
  final int? initialRating;
  final String? initialComment;
  final WidgetBuilder? passengerReportBuilder;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late final TextEditingController _commentController;
  late int _rating;

  @override
  void initState() {
    super.initState();
    _commentController = TextEditingController(
      text: widget.initialComment ?? '',
    );
    _rating = widget.initialRating ?? 0;
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dialogContentWidth = (MediaQuery.sizeOf(context).width - 96)
        .clamp(200.0, 420.0)
        .toDouble();

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 480),
      title: Text(
        widget.hasReviewed ? 'Update your review' : 'Review this rider',
      ),
      content: SizedBox(
        width: dialogContentWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('How was your ride together?'),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final star = index + 1;
                return IconButton(
                  tooltip: '$star star${star == 1 ? '' : 's'}',
                  onPressed: () => setState(() => _rating = star),
                  icon: Icon(
                    star <= _rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: AppColors.primary,
                    size: 30,
                  ),
                );
              }),
            ),
            TextField(
              controller: _commentController,
              maxLength: 1000,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Comment (optional)',
                alignLabelWithHint: true,
              ),
            ),
            const Text(
              'Your name will not appear with your review.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            if (widget.passengerReportBuilder case final builder?)
              _PassengerReportAction(builder: builder),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _rating == 0
              ? null
              : () => Navigator.pop(
                  context,
                  _ReviewDraft(
                    rating: _rating,
                    comment: _commentController.text.trim().isEmpty
                        ? null
                        : _commentController.text.trim(),
                  ),
                ),
          child: Text(widget.hasReviewed ? 'Save changes' : 'Submit'),
        ),
      ],
    );
  }
}

class _ErrorBlock extends StatelessWidget {
  const _ErrorBlock({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final notFound = extractErrorCode(error) == 404;

    return Column(
      children: [
        Text(
          notFound
              ? 'This profile is no longer available.'
              : "We couldn't load this profile.",
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        if (!notFound)
          TextButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    );
  }
}
