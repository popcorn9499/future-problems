import 'package:flutter/material.dart';

import '../../../core/models/user.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/models/user_review.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/avatar_color_option.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/user_avatar.dart';
import 'edit_profile_page.dart';
import '../profile_controller.dart';
import '../profile_service.dart';
import 'user_rating_view.dart';

typedef ProfileEditCallback = Future<UserProfile?> Function(
  User user,
  UserProfile profile,
);

class DisplayProfilePage extends StatefulWidget {
  const DisplayProfilePage({
    super.key,
    required this.user,
    required this.profile,
    required this.currentUserId,
    this.onEdit,
    this.onEditProfile,
    this.onAccountDeleted,
    this.profileService,
  });

  final User user;
  final UserProfile profile;
  final String currentUserId;
  final VoidCallback? onEdit;
  final ProfileEditCallback? onEditProfile;
  final VoidCallback? onAccountDeleted;
  final ProfileService? profileService;

  @override
  State<DisplayProfilePage> createState() => _DisplayProfilePageState();
}

class _DisplayProfilePageState extends State<DisplayProfilePage> {
  late final ProfileController _controller;
  late final ProfileService _profileService;
  late User _user;
  late UserProfile _profile;
  Future<UserReviewSummary>? _reviews;

  bool get _isOwnProfile => widget.profile.userId == widget.currentUserId;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _profile = widget.profile;
    _controller = ProfileController(ProfileService());
    _profileService = widget.profileService ?? ProfileService();
    if (_isOwnProfile) _loadReviews();
  }

  @override
  void didUpdateWidget(covariant DisplayProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user != widget.user) _user = widget.user;
    if (oldWidget.profile != widget.profile) _profile = widget.profile;
    if (oldWidget.profile != widget.profile ||
        oldWidget.currentUserId != widget.currentUserId) {
      _reviews = null;
      if (_isOwnProfile) _loadReviews();
    }
  }

  void _loadReviews() {
    _reviews = _profileService.getUserReviews(userId: _user.email);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        icon: const Icon(
          Icons.warning_amber_rounded,
          color: AppColors.error,
          size: 52,
        ),
        title: const Text('Delete your account?'),
        content: const SizedBox(
          width: 320,
          child: Text(
            'This action cannot be undone. You will be signed out and cannot '
            'sign in or register again with this email.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yes, delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final deleted = await _controller.deleteAccount();
    if (!mounted) return;
    if (deleted) {
      widget.onAccountDeleted?.call();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _controller.errorMessage ?? 'Unable to delete your account.',
          ),
        ),
      );
    }
  }

  Future<void> _editProfile() async {
    late final UserProfile? updatedProfile;
    if (widget.onEditProfile != null) {
      updatedProfile = await widget.onEditProfile!.call(_user, _profile);
    } else if (widget.onEdit != null) {
      widget.onEdit!.call();
      return;
    } else {
      updatedProfile = await Navigator.of(context).push<UserProfile>(
        MaterialPageRoute(
          builder: (_) => EditProfilePage(user: _user, profile: _profile),
        ),
      );
    }

    if (!mounted || updatedProfile == null) return;
    final profile = updatedProfile;

    setState(() {
      _profile = profile;
      _user = User(
        id: _user.id,
        firstName: profile.firstName,
        lastName: profile.lastName,
        email: _user.email,
        verified: _user.verified,
        isDeleted: _user.isDeleted,
      );
    });
    SessionService.updateCachedProfile(profile);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        const SizedBox(height: 16),
                        Center(
                          child: UserAvatar(
                            firstName: _user.firstName,
                            lastName: _user.lastName,
                            radius: 50,
                            backgroundColor:
                                AvatarColorOption.getBackgroundColor(
                                  _profile.avatarColor,
                                ),
                            textColor: AvatarColorOption.getTextColor(
                              _profile.avatarColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: Text(
                            _profile.firstName +
                                (_profile.lastName != null
                                    ? ' ${_profile.lastName}'
                                    : ''),
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (_isOwnProfile) ...[
                          const SizedBox(height: 8),
                          FutureBuilder<UserReviewSummary>(
                            future: _reviews,
                            builder: (context, snapshot) {
                              if (snapshot.hasError) {
                                return Center(
                                  child: TextButton(
                                    onPressed: () => setState(_loadReviews),
                                    child: const Text(
                                      'Could not load ratings. Try again.',
                                    ),
                                  ),
                                );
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
                              return UserRatingStars(
                                summary: snapshot.data!,
                                onTap: () => showUserReviewsSheet(
                                  context,
                                  summary: snapshot.data!,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: OutlinedButton.icon(
                              onPressed: _editProfile,
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Edit Profile'),
                            ),
                          ),
                        ],
                        const SizedBox(height: 32),
                        if (_hasText(_profile.description))
                          _section(context, 'About Me', _profile.description!),
                        if (_profile.displayAge != null)
                          _section(
                            context,
                            'Age',
                            _profile.displayAge.toString(),
                          ),
                        if (_hasText(_profile.pronouns))
                          _section(context, 'Pronouns', _profile.pronouns!),
                      ],
                    ),
                  ),
                  if (_isOwnProfile)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 70),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _controller.isLoading
                                  ? null
                                  : _confirmDeleteAccount,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error,
                                side: const BorderSide(
                                  color: AppColors.error,
                                  width: 1.5,
                                ),
                                minimumSize: const Size.fromHeight(52),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: _controller.isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.error,
                                      ),
                                    )
                                  : const Icon(Icons.delete_outline),
                              label: Text(
                                _controller.isLoading
                                    ? 'Deleting account…'
                                    : 'Delete Account',
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_controller.isLoading)
              const Align(
                alignment: Alignment.topCenter,
                child: LinearProgressIndicator(),
              ),
          ],
        ),
      ),
    );
  }

  bool _hasText(String? value) => value != null && value.trim().isNotEmpty;

  Widget _section(BuildContext context, String title, String value) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Card(
          color: Colors.white,
          margin: const EdgeInsets.symmetric(vertical: 8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: ListTile(title: Text(title), subtitle: Text(value)),
          ),
        ),
      ),
    );
  }
}
