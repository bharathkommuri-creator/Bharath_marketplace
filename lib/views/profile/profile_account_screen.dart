import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/block_provider.dart';
import '../../providers/chat_notification_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../theme/app_theme.dart';
import '../admin/admin_moderation_screen.dart';
import 'widgets/blocked_users_dialog.dart';import 'widgets/help_faq_dialog.dart';

class ProfileAccountScreen extends StatefulWidget {
  const ProfileAccountScreen({super.key});

  @override
  State<ProfileAccountScreen> createState() => _ProfileAccountScreenState();
}

enum _AvatarMenuAction { camera, gallery, remove }

class _ProfileAccountScreenState extends State<ProfileAccountScreen> {
  final _editFormKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isEditingProfile = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _startEditingProfile(Profile? profile) {
    _fullNameController.text = profile?.fullName ?? '';
    _phoneController.text = profile?.phone ?? '';
    setState(() => _isEditingProfile = true);
  }

  void _cancelEditingProfile() {
    setState(() => _isEditingProfile = false);
  }

  Future<void> _saveProfileEdits(BuildContext context) async {
    if (!_editFormKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final ok = await auth.updateProfileDetails(
      fullName: _fullNameController.text,
      phone: _phoneController.text,
    );
    if (!context.mounted) return;
    if (ok) {
      final updated = auth.currentProfile;
      if (updated != null) {
        context
            .read<MarketplaceProvider>()
            .syncSellerName(updated.id, updated.fullName);
      }
      setState(() => _isEditingProfile = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: AppTheme.primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.lastError ?? 'Unable to update profile.'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _pickAndUploadFromSource(
    BuildContext context,
    ImageSource source,
  ) async {
    final auth = context.read<AuthProvider>();
    final picker = ImagePicker();

    XFile? picked;
    try {
      picked = await picker.pickImage(source: source);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open photo picker: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    final ext = picked.name.contains('.') ? picked.name.split('.').last : 'jpg';
    final ok = await auth.updateAvatar(bytes, ext);

    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile picture updated & optimized!'),
          backgroundColor: AppTheme.primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.lastError ?? 'Unable to update profile picture.',
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _removeAvatar(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final removed = await auth.removeAvatar();
    if (!context.mounted) return;
    if (removed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile picture removed.'),
          backgroundColor: AppTheme.primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.lastError ?? 'Unable to remove profile picture.'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleAvatarTap(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final hasAvatar = auth.currentProfile?.avatarUrl != null &&
        auth.currentProfile!.avatarUrl!.trim().isNotEmpty;
    final isWideOrWeb = kIsWeb || MediaQuery.of(context).size.width >= 600;

    // On Web/Desktop when no avatar exists yet, open the file selector in 1 click
    if (isWideOrWeb && !hasAvatar) {
      await _pickAndUploadFromSource(context, ImageSource.gallery);
      return;
    }

    final action = await showModalBottomSheet<_AvatarMenuAction>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                hasAvatar ? 'Profile Photo' : 'Add Profile Photo',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Photos are automatically cropped & shrunk (~25 KB) to save storage.',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              if (!isWideOrWeb)
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_rounded,
                    color: AppTheme.primaryGreen,
                  ),
                  title: const Text('Take Photo'),
                  onTap: () =>
                      Navigator.pop(sheetCtx, _AvatarMenuAction.camera),
                ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_rounded,
                  color: AppTheme.primaryGreen,
                ),
                title: Text(
                  isWideOrWeb ? 'Upload New Photo' : 'Choose from Gallery',
                ),
                onTap: () => Navigator.pop(sheetCtx, _AvatarMenuAction.gallery),
              ),
              if (hasAvatar)
                ListTile(
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.red.shade700,
                  ),
                  title: Text(
                    'Remove Current Photo',
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () =>
                      Navigator.pop(sheetCtx, _AvatarMenuAction.remove),
                ),
            ],
          ),
        ),
      ),
    );

    if (action == null || !context.mounted) return;
    switch (action) {
      case _AvatarMenuAction.camera:
        await _pickAndUploadFromSource(context, ImageSource.camera);
        break;
      case _AvatarMenuAction.gallery:
        await _pickAndUploadFromSource(context, ImageSource.gallery);
        break;
      case _AvatarMenuAction.remove:
        await _removeAvatar(context);
        break;
    }
  }

  Future<void> _openExternalLink(BuildContext context, String urlOrPath) async {
    final Uri uri;
    if (urlOrPath.startsWith('http://') ||
        urlOrPath.startsWith('https://') ||
        urlOrPath.startsWith('mailto:')) {
      uri = Uri.parse(urlOrPath);
    } else {
      final base = kIsWeb ? Uri.base.origin : 'https://resalehub.in';
      uri = Uri.parse('$base$urlOrPath');
    }

    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Open $uri in your browser or email app.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showAccountInfoDialog(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String body,
    String? actionLabel,
    String? actionTarget,
    String? secondaryLabel,
    String? secondaryTarget,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: AppTheme.lightMintBg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppTheme.primaryGreen, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
            ),
          ],
        ),
        content: SelectionArea(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Text(
                body,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.textDark,
                  height: 1.55,
                ),
              ),
            ),
          ),
        ),
        actions: [
          if (secondaryLabel != null && secondaryTarget != null)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openExternalLink(context, secondaryTarget);
              },
              child: Text(
                secondaryLabel,
                style: const TextStyle(
                  color: AppTheme.primaryGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (actionLabel != null && actionTarget != null)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openExternalLink(context, actionTarget);
              },
              child: Text(
                actionLabel,
                style: const TextStyle(
                  color: AppTheme.primaryGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Got It',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showDeleteAccountDialog(BuildContext context) async {
    final confirmController = TextEditingController();
    bool isDeleting = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final canConfirm =
              confirmController.text.trim().toUpperCase() == 'DELETE' &&
                  !isDeleting;
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.warning_amber_rounded,
                      color: Colors.red.shade700, size: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Delete Account',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This permanently deletes your profile, active listings, uploaded photos, and chat history. This action cannot be undone.',
                  style: TextStyle(
                      fontSize: 13.5, color: AppTheme.textMuted, height: 1.5),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Type DELETE to confirm:',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: confirmController,
                  enabled: !isDeleting,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    hintText: 'DELETE',
                    isDense: true,
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: isDeleting ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel',
                    style: TextStyle(color: AppTheme.textMuted)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: canConfirm
                    ? () async {
                        setDialogState(() => isDeleting = true);
                        final auth = context.read<AuthProvider>();
                        final marketplace = context.read<MarketplaceProvider>();
                        final notifs = context.read<ChatNotificationProvider>();
                        final userId = auth.currentProfile?.id ?? '';
                        final imageUrls = userId.isEmpty
                            ? <String>[]
                            : marketplace
                                .userListings(userId)
                                .expand((l) => l.booking.galleryImages)
                                .toList();

                        final deleted = await auth.deleteAccount(
                          listingImageUrls: imageUrls,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (!context.mounted) return;
                        if (deleted) {
                          notifs.reset();
                          marketplace.loadListings();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Your account and data have been permanently deleted.'),
                              backgroundColor: AppTheme.primaryGreen,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(auth.lastError ??
                                  'Unable to delete account right now.'),
                              backgroundColor: Colors.red.shade700,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    : null,
                child: isDeleting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Delete Forever',
                        style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
    confirmController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.currentProfile;
    final memberSince = profile?.createdAt;

    final roleColor = auth.currentRole == UserRole.serviceProvider
        ? const Color(0xFF2563EB)
        : auth.currentRole == UserRole.seller
            ? AppTheme.primaryGreen
            : const Color(0xFF7C3AED);

    final isDesktop = MediaQuery.of(context).size.width >= 768;

    final profileCard = _buildProfileCard(
      context,
      auth: auth,
      profile: profile,
      roleColor: roleColor,
      memberSince: memberSince,
    );
    final guidesCard = _buildGuidesCard(context);
    final authActions = _buildAuthActions(context, auth);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Row(
          children: [
            Image.asset('assets/images/logo.png', height: 26),
            const SizedBox(width: 10),
            const Text('My Account', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.textDark)),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          isDesktop ? 24 : 14,
          isDesktop ? 22 : 12,
          isDesktop ? 24 : 14,
          isDesktop ? 28 : 96,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: isDesktop
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 11,
                        child: Column(
                          children: [
                            profileCard,
                            const SizedBox(height: 16),
                            _NotificationSettingsCard(),
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 10,
                        child: Column(
                          children: [
                            guidesCard,
                            const SizedBox(height: 16),
                            authActions,
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      profileCard,
                      const SizedBox(height: 12),
                      guidesCard,
                      const SizedBox(height: 12),
                      _NotificationSettingsCard(),
                      const SizedBox(height: 14),
                      authActions,
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard(
    BuildContext context, {
    required AuthProvider auth,
    required Profile? profile,
    required Color roleColor,
    required DateTime? memberSince,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [roleColor.withOpacity(0.08), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: roleColor.withOpacity(0.22)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: _isEditingProfile
          ? _buildInlineEditForm(context, auth, profile, roleColor)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Compact 64x64 clickable avatar with camera badge
                MouseRegion(
                  cursor: auth.isUploadingAvatar
                      ? SystemMouseCursors.basic
                      : SystemMouseCursors.click,
                  child: GestureDetector(
                    key: const Key('profile_avatar_tap_target'),
                    onTap: auth.isUploadingAvatar
                        ? null
                        : () => _handleAvatarTap(context),
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: roleColor.withOpacity(0.45),
                              width: 2.5,
                            ),
                          ),
                          child: ClipOval(
                            child: auth.isUploadingAvatar
                                ? Container(
                                    color: AppTheme.lightMintBg,
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppTheme.primaryGreen,
                                      ),
                                    ),
                                  )
                                : (profile?.avatarUrl != null &&
                                        profile!.avatarUrl!.isNotEmpty
                                    ? Image.network(
                                        profile.avatarUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            _buildInitialsAvatar(
                                          profile.fullName,
                                          roleColor,
                                        ),
                                      )
                                    : _buildInitialsAvatar(
                                        profile?.fullName ?? 'U',
                                        roleColor,
                                      )),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryGreen,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.8),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.15),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              profile?.fullName ?? 'Demo User',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.textDark,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            key: const Key('edit_profile_button'),
                            onPressed: auth.isSavingProfile
                                ? null
                                : () => _startEditingProfile(profile),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primaryGreen,
                              side: BorderSide(
                                color: AppTheme.primaryGreen.withOpacity(0.45),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 14),
                            label: const Text(
                              'Edit Profile',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile?.email ?? 'user@resalehub.com',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      if (profile?.phone != null &&
                          profile!.phone!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.phone_outlined,
                              size: 12.5,
                              color: AppTheme.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                profile.phone!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: roleColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: roleColor.withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              'Role: ${auth.currentRole.nameString}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: roleColor,
                              ),
                            ),
                          ),
                          if (memberSince != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFFFDE68A),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.event_available_rounded,
                                    color: Color(0xFFD97706),
                                    size: 12,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Since ${DateFormat('MMM yyyy').format(memberSince)}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF92400E),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildInlineEditForm(
    BuildContext context,
    AuthProvider auth,
    Profile? profile,
    Color roleColor,
  ) {
    return Form(
      key: _editFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.edit_note_rounded,
                color: AppTheme.primaryGreen,
                size: 20,
              ),
              const SizedBox(width: 6),
              const Text(
                'Edit Profile',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  profile?.email ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('edit_profile_name_field'),
            controller: _fullNameController,
            enabled: !auth.isSavingProfile,
            textCapitalization: TextCapitalization.words,
            maxLength: 80,
            decoration: InputDecoration(
              labelText: 'Full Name',
              hintText: 'Enter your full name',
              counterText: '',
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              prefixIcon: const Icon(
                Icons.person_outline_rounded,
                color: AppTheme.primaryGreen,
                size: 19,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            validator: (v) => AuthProvider.validateFullName(v ?? ''),
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: const Key('edit_profile_phone_field'),
            controller: _phoneController,
            enabled: !auth.isSavingProfile,
            keyboardType: TextInputType.phone,
            maxLength: 20,
            decoration: InputDecoration(
              labelText: 'Mobile Number',
              hintText: '+91 98765 43210',
              counterText: '',
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              prefixIcon: const Icon(
                Icons.phone_android_rounded,
                color: AppTheme.primaryGreen,
                size: 19,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            validator: (v) => AuthProvider.validateMobileNumber(v ?? ''),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  key: const Key('cancel_edit_profile_button'),
                  onPressed: auth.isSavingProfile ? null : _cancelEditingProfile,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textMuted,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  key: const Key('save_edit_profile_button'),
                  onPressed: auth.isSavingProfile
                      ? null
                      : () => _saveProfileEdits(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: auth.isSavingProfile
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 16),
                  label: Text(
                    auth.isSavingProfile ? 'Saving...' : 'Save Changes',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuidesCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _buildSettingsTile(
              icon: Icons.shield_outlined,
              title: 'Direct Handover & Safety Guide',
              subtitle:
                  'ResaleHub does not hold payments — confirm transfers directly with the host before paying.',
              onTap: () => _showAccountInfoDialog(
                context,
                icon: Icons.shield_outlined,
                title: 'Direct Handover & Safety Guide',
                body:
                    'ResaleHub is a non-custodial peer-to-peer connection platform. We do not collect, hold, or escrow funds between buyers and sellers.\n\n'
                    'Before sending any payment to a seller:\n'
                    '1. Call or visit the official hotel, venue, or service provider desk directly.\n'
                    '2. Confirm the booking reference, event dates, and guest name-transfer policy.\n'
                    '3. Settle payment only after the host confirms the reservation can be reassigned to your name.\n'
                    '4. Use "Report Listing" on any ad page if a listing looks suspicious.',
                secondaryLabel: 'Privacy Policy',
                secondaryTarget: '/privacy.html',
                actionLabel: 'Terms of Use',
                actionTarget: '/terms.html',
              ),
            ),
            const Divider(height: 1, indent: 56),
            _buildSettingsTile(
              icon: Icons.verified_outlined,
              title: 'Service Provider Verification',
              subtitle:
                  'How to verify booking details directly with hotels, venues & vendors.',
              onTap: () => _showAccountInfoDialog(
                context,
                icon: Icons.verified_outlined,
                title: 'Service Provider Verification',
                body:
                    'Every listing includes the host property or vendor name and contact number for logged-in members.\n\n'
                    '• Cross-check the host phone number against the venue\'s official website or Google Maps listing.\n'
                    '• Ask the front desk or vendor manager whether guest reassignment carries any fee or deadline.\n'
                    '• Obtain written confirmation (email or official receipt) from the host once your name is updated on the reservation.',
                actionLabel: 'Terms of Use',
                actionTarget: '/terms.html',
              ),
            ),
            const Divider(height: 1, indent: 56),
            _buildBlockedUsersTile(context),
            if (Provider.of<AuthProvider>(context).isAdmin) ...[
              const Divider(height: 1, indent: 56),
              _buildSettingsTile(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Founder Moderation Panel',
                subtitle: 'Review reports, take down listings & verify ads.',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: '/admin'),
                    builder: (_) => const AdminModerationScreen(),
                  ),
                ),
              ),
            ],
            const Divider(height: 1, indent: 56),
            _buildSettingsTile(
              icon: Icons.help_outline_rounded,
              title: 'Help & Support',
              subtitle: 'FAQs, safety assistance & direct email support.',
              onTap: () => HelpFaqDialog.show(
                context,
                onOpenLink: (target) => _openExternalLink(context, target),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlockedUsersTile(BuildContext context) {
    final blockProvider = Provider.of<BlockProvider?>(context);
    final blockedCount = blockProvider?.blockedUserIds.length ?? 0;
    final subtitle = blockedCount > 0
        ? '$blockedCount blocked ${blockedCount == 1 ? 'member' : 'members'} — tap to manage or unblock.'
        : "Manage members you've blocked from messaging you.";

    return _buildSettingsTile(
      icon: Icons.block_rounded,
      title: 'Blocked Users',
      subtitle: subtitle,
      onTap: () => BlockedUsersDialog.show(context),
    );
  }

  Widget _buildAuthActions(BuildContext context, AuthProvider auth) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade50,
                foregroundColor: Colors.red.shade700,
                elevation: 0,
                side: BorderSide(color: Colors.red.shade200),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.logout_rounded, size: 17),
              label: const Text(
                'Sign Out',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
              onPressed: () => auth.logout(),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade800,
                side: BorderSide(color: Colors.red.shade300),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.delete_forever_outlined, size: 17),
              label: const Text(
                'Delete Account',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              onPressed: auth.isLoading
                  ? null
                  : () => _showDeleteAccountDialog(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInitialsAvatar(String name, Color color) {
    return Container(
      color: color.withOpacity(0.12),
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'U',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppTheme.lightMintBg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: AppTheme.primaryGreen, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppTheme.textDark)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppTheme.textMuted),
      onTap: onTap,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Notification Settings Card (extracted as separate StatefulWidget so it
// can handle async permission flow without rebuilding the whole screen).
// ─────────────────────────────────────────────────────────────────────────────
class _NotificationSettingsCard extends StatefulWidget {
  @override
  State<_NotificationSettingsCard> createState() => _NotificationSettingsCardState();
}

class _NotificationSettingsCardState extends State<_NotificationSettingsCard> {
  bool _requesting = false;

  Future<void> _onToggle(BuildContext context, bool value) async {
    final notifProvider = context.read<ChatNotificationProvider>();

    if (value && !kIsWeb && Platform.isAndroid) {
      // On Android 13+ (API 33+), we need to show a rationale dialog before
      // enabling, because POST_NOTIFICATIONS is a runtime permission.
      setState(() => _requesting = true);
      try {
        final granted = await _requestAndroidNotificationPermission(context);
        if (!granted) {
          setState(() => _requesting = false);
          return; // User denied — keep notifications off
        }
      } catch (_) {}
      setState(() => _requesting = false);
    }

    await notifProvider.setNotificationsEnabled(value);
  }

  Future<bool> _requestAndroidNotificationPermission(BuildContext context) async {
    // Show a nice explanation dialog first
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.lightMintBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.notifications_active_rounded, color: AppTheme.primaryGreen, size: 22),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text('Enable Notifications', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        content: const Text(
          'Allow ResaleHub to send you in-app banners when you receive new messages or booking updates.\n\nYou can turn this off at any time from Settings.',
          style: TextStyle(fontSize: 13.5, height: 1.55),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not now', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Allow'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final notifProvider = context.watch<ChatNotificationProvider>();
    final isEnabled = notifProvider.notificationsEnabled;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          // Section header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isEnabled ? AppTheme.lightMintBg : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isEnabled ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
                    color: isEnabled ? AppTheme.primaryGreen : AppTheme.textMuted,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Notifications',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textDark),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Main toggle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: SwitchListTile.adaptive(
              value: isEnabled,
              onChanged: _requesting ? null : (v) => _onToggle(context, v),
              activeColor: AppTheme.primaryGreen,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              secondary: _requesting
                  ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryGreen),
                    )
                  : null,
              title: const Text(
                'In-App Message Alerts',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppTheme.textDark),
              ),
              subtitle: Text(
                isEnabled
                    ? 'You\'ll see a banner when a new message arrives'
                    : 'Notifications are paused — tap to re-enable',
                style: TextStyle(
                  fontSize: 12,
                  color: isEnabled ? AppTheme.textMuted : Colors.red.shade400,
                ),
              ),
            ),
          ),
          if (isEnabled) ...[
            const Divider(height: 1, indent: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 13, color: AppTheme.primaryGreen.withOpacity(0.7)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Banners appear for new messages and booking updates. Auto-checks every 15 seconds.',
                      style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
        ],
      ),
      ),
    );
  }
}
