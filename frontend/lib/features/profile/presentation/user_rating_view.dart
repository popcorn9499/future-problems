import 'package:flutter/material.dart';

import '../../../core/models/user_review.dart';
import '../../../core/theme/app_colors.dart';

class UserRatingStars extends StatelessWidget {
  const UserRatingStars({
    super.key,
    required this.summary,
    required this.onTap,
  });

  final UserReviewSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rating = (summary.averageRating ?? 0).clamp(0.0, 5.0).toDouble();

    return Center(
      child: Semantics(
        label: summary.averageRating == null
            ? 'No user rating'
            : '${summary.averageRating!.toStringAsFixed(1)} out of 5 stars, '
                  '${summary.reviewCount} reviews',
        button: true,
        child: Tooltip(
          message: 'Read anonymous reviews',
          child: InkWell(
            key: const Key('user-rating-stars'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(5, (index) {
                final fill = (rating - index).clamp(0.0, 1.0).toDouble();
                return SizedBox(
                  width: 28,
                  height: 30,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 26,
                        color: AppColors.border,
                      ),
                      ClipRect(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: fill,
                          child: const Icon(
                            Icons.star_rounded,
                            size: 26,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showUserReviewsSheet(
  BuildContext context, {
  required UserReviewSummary summary,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (_) => _AnonymousReviewsSheet(summary: summary),
  );
}

class _AnonymousReviewsSheet extends StatelessWidget {
  const _AnonymousReviewsSheet({required this.summary});

  final UserReviewSummary summary;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                summary.reviewCount == 1
                    ? 'Reviews (1)'
                    : 'Reviews (${summary.reviewCount})',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              const Text(
                'All reviews are anonymous.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              if (summary.reviews.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    summary.averageRating == null
                        ? 'No user rating yet.'
                        : 'No written comments yet.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: summary.reviews.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final review = summary.reviews[index];
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.textSecondary.withValues(
                              alpha: 0.2,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '${'★' * review.rating}${'☆' * (5 - review.rating)}',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 16,
                                  ),
                                ),
                                const Spacer(),
                                const Text(
                                  'Anonymous',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(review.comment),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
