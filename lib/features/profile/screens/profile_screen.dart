import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:king_live/core/models/app_user.dart';
import 'package:king_live/features/profile/widgets/followers_sheet.dart';

import '../bloc/profile_bloc.dart';

class ProfileScreen extends StatefulWidget {
  final String userId;
  const ProfileScreen({super.key, required this.userId});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    context.read<ProfileBloc>().add(LoadProfileEvent(widget.userId));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileBloc, ProfileState>(
      listenWhen: (p, c) => p.error != c.error && c.error != null,
      listener: (ctx, state) {
        if (state.error != null) {
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content:         Text(state.error!),
            backgroundColor: const Color(0xFFE74C3C),
          ));
        }
      },
      builder: (ctx, state) {
        if (state.status == ProfileStatus.loading ||
            state.user == null) {
          return const Scaffold(
            backgroundColor: Color(0xFF0F0A1A),
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFFFFD700)),
            ),
          );
        }

        final user = state.user!;
        return Scaffold(
          backgroundColor: const Color(0xFF0F0A1A),
          body: RefreshIndicator(
            color:           const Color(0xFFFFD700),
            backgroundColor: const Color(0xFF1A0A2E),
            onRefresh: () async =>
                ctx.read<ProfileBloc>().add(LoadProfileEvent(widget.userId)),
            child: CustomScrollView(
              slivers: [
                // ── Sliver app bar with cover photo + avatar ───────────────
                // Avatar lives inside FlexibleSpaceBar so it shares the same
                // layer as the cover and renders correctly on top of it.
                // expandedHeight = 220 (cover) + 44 (avatar bottom-half below cover).
                SliverAppBar(
                  expandedHeight: 264,
                  pinned:         true,
                  backgroundColor: const Color(0xFF0F0A1A),
                  leading: IconButton(
                    icon:      const Icon(Icons.arrow_back_ios, color: Colors.white),
                    onPressed: () => context.pop(),
                  ),
                  actions: [
                    if (state.isMe)
                      IconButton(
                        icon:      const Icon(Icons.edit_outlined, color: Colors.white),
                        onPressed: () => _showEditSheet(ctx, user.bio ?? ''),
                      ),
                    if (state.isMe)
                      PopupMenuButton<String>(
                        icon:  const Icon(Icons.settings_outlined,
                            color: Colors.white),
                        color: const Color(0xFF1A0A2E),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(
                                color: Color(0xFF2D1B4E))),
                        onSelected: (val) {
                          if (val == 'stats') {
                            showModalBottomSheet(
                              context:            ctx,
                              isScrollControlled: true,
                              backgroundColor:    Colors.transparent,
                              builder: (_) => _StatsSheet(user: user),
                            );
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'stats',
                            child: Row(
                              children: [
                                Icon(Icons.bar_chart,
                                    color: Color(0xFFFFD700), size: 18),
                                SizedBox(width: 10),
                                Text('My Stats',
                                    style: TextStyle(color: Colors.white)),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      children: [
                        // Cover fills top 220 px; bottom 44 px reserved for avatar
                        Positioned(
                          top: 0, left: 0, right: 0, bottom: 44,
                          child: _CoverPhoto(
                            
                            coverUrl:    user.coverUrl,
                            isMe:        state.isMe,
                            isUploading: state.uploadingField == 'cover',
                            onTap: state.isMe
                                ? () => _pickImage(ctx, 'cover')
                                : null,
                          ),
                        ),
                        // Avatar at bottom-left, half-overlapping the cover edge
                        Positioned(
                          bottom: 0, left: 16,
                          child: _AvatarWidget(
                            avatarUrl:   user.avatarUrl,
                            frameUrl:    user.frameUrl,
                            isMe:        state.isMe,
                            isUploading: state.uploadingField == 'avatar',
                            onTap: state.isMe
                                ? () => _pickImage(ctx, 'avatar')
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      // ── Follow/Message buttons (other-user profiles only) ──
                      if (!state.isMe)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _ActionButtons(
                              isFollowing: state.isFollowing,
                              onFollow: () => ctx.read<ProfileBloc>().add(
                                ToggleFollowEvent(
                                  targetUserId: user.id,
                                  isFollowing:  state.isFollowing,
                                ),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),

                      // ── Name & info ───────────────────────────────────────
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    user.displayName ?? user.username,
                                    style: const TextStyle(
                                      color:      Colors.white,
                                      fontSize:   20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (user.isVerified) ...[
                                  const SizedBox(width: 6),
                                  const Icon(Icons.verified,
                                      color: Color(0xFFFFD700), size: 18),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text('ID: ${user.id + 100000}',
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 13)),
                            if (user.bio != null &&
                                user.bio!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                user.bio!,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 13),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                            const SizedBox(height: 10),
                            // Level badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [
                                  Color.fromARGB(255, 183, 30, 214),
                                  Color.fromARGB(255, 137, 2, 87)
                                ]),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Lv. ${user.level}  👑',
                                style: const TextStyle(
                                  color:      Colors.white,
                                  fontSize:   12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── Stats ─────────────────────────────────────────────
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            _StatPill(
                              label: 'Followers',
                              value: _fmt(user.followerCount),
                              onTap: () => showModalBottomSheet(
                                context:            ctx,
                                isScrollControlled: true,
                                backgroundColor:    Colors.transparent,
                                builder: (_) => FollowersSheet(
                                  userId:      user.id.toString(),
                                  isFollowers: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            _StatPill(
                              label: 'Following',
                              value: _fmt(user.followingCount),
                              onTap: () => showModalBottomSheet(
                                context:            ctx,
                                isScrollControlled: true,
                                backgroundColor:    Colors.transparent,
                                builder: (_) => FollowersSheet(
                                  userId:      user.id.toString(),
                                  isFollowers: false,
                                ),
                              ),
                            ),
                                
                            const SizedBox(width: 10),
                            const _StatPill(
                                label: 'Streams',
                                value: '—'),
                            const SizedBox(width: 10),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── Wallet (only my profile) ──────────────────────────
                      if (state.isMe)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              Expanded(
                                child: _WalletCard(
                                  icon:  '🪙',
                                  label: 'Coins',
                                  value: _fmt(user.coinBalance),
                                  color: const Color(0xFFFFD700),
                                  onTap: () => context.push('/wallet'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _WalletCard(
                                  icon:  '💎',
                                  label: 'Diamonds',
                                  value: _fmt(user.diamondBalance),
                                  color: const Color(0xFF3498DB),
                                  onTap: () => context.push('/wallet'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (state.isMe) const SizedBox(height: 16),

                      // ── Divider ───────────────────────────────────────────
                      const Divider(color: Color(0xFF2D1B4E), height: 1),
                      const SizedBox(height: 16),

                      // ── Recent streams grid ───────────────────────────────
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Recent Streams',
                            style: TextStyle(
                              color:      Colors.white,
                              fontSize:   16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics:    const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount:   3,
                            childAspectRatio: 0.72,
                            crossAxisSpacing: 8,
                            mainAxisSpacing:  8,
                          ),
                          itemCount:   6,
                          itemBuilder: (_, i) => Container(
                            decoration: BoxDecoration(
                              color:        const Color(0xFF1A1035),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Center(
                              child: Icon(Icons.play_circle_outline,
                                  color: Color(0xFF6C3483), size: 32),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 60),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Future<void> _pickImage(BuildContext ctx, String field) async {
    final source = await _showSourcePicker(ctx);
    if (source == null) return;

    final xf = await _picker.pickImage(
      source:    source,
      maxWidth:  field == 'cover' ? 1920 : 800,
      maxHeight: field == 'cover' ? 1080 : 800,
    );
    if (xf == null) return;

    // Crop
    final cropped = await ImageCropper().cropImage(
      sourcePath:   xf.path,
      aspectRatio:  field == 'cover'
          ? const CropAspectRatio(ratioX: 16, ratioY: 9)
          : const CropAspectRatio(ratioX: 1, ratioY: 1),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle:              field == 'cover' ? 'Crop Cover' : 'Crop Avatar',
          toolbarColor:              const Color(0xFF1A0A2E),
          toolbarWidgetColor:        Colors.white,
          backgroundColor:           const Color(0xFF0F0A1A),
          activeControlsWidgetColor: const Color(0xFFFFD700),
          lockAspectRatio:           true,
          hideBottomControls:        false,
          showCropGrid:              true,
          initAspectRatio: field == 'cover'
              ? CropAspectRatioPreset.ratio16x9
              : CropAspectRatioPreset.square,
        ),
        IOSUiSettings(
          title:                  field == 'cover' ? 'Crop Cover' : 'Crop Avatar',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
          aspectRatioPickerButtonHidden: true,
          rotateClockwiseButtonHidden: false,
          hidesNavigationBar: false,
        ),
      ],
    );
    if (cropped == null) return;

    if (!ctx.mounted) return;
    if (field == 'avatar') {
      ctx.read<ProfileBloc>().add(UploadAvatarEvent(File(cropped.path)));
    } else {
      ctx.read<ProfileBloc>().add(UploadCoverEvent(File(cropped.path)));
    }
  }

  Future<ImageSource?> _showSourcePicker(BuildContext ctx) {
    return showModalBottomSheet<ImageSource>(
      context:         ctx,
      backgroundColor: const Color(0xFF1A0A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width:  40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color:        Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined,
                  color: Colors.white70),
              title: const Text('Choose from Gallery',
                  style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined,
                  color: Colors.white70),
              title: const Text('Take a Photo',
                  style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showEditSheet(BuildContext ctx, String currentBio) {
    final ctrl = TextEditingController(text: currentBio);
    showModalBottomSheet(
      context:            ctx,
      backgroundColor:    const Color(0xFF1A0A2E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
          left:   20,
          right:  20,
          top:    20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Edit Bio',
              style: TextStyle(
                color:      Colors.white,
                fontSize:   18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              style:      const TextStyle(color: Colors.white),
              maxLines:   4,
              maxLength:  300,
              decoration: const InputDecoration(
                hintText:    'Tell the world about yourself…',
                counterStyle: TextStyle(color: Colors.white38),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  ctx.read<ProfileBloc>().add(UpdateBioEvent(ctrl.text.trim()));
                  Navigator.pop(sheetCtx);
                  ctrl.dispose();
                },
                child: const Text('Save'),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────

class _CoverPhoto extends StatelessWidget {
  final String?      coverUrl;
  final bool         isMe;
  final bool         isUploading;
  final VoidCallback? onTap;

  const _CoverPhoto({
    required this.coverUrl,
    required this.isMe,
    required this.isUploading,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Cover image or gradient
          coverUrl != null && coverUrl!.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl:   coverUrl!,
                  fit:        BoxFit.cover,
                  errorWidget: (_, __, ___) => _GradientBg(),
                )
              : _GradientBg(),

          // Dark gradient at bottom
          Positioned(
            bottom: 0,
            left:   0,
            right:  0,
            height: 60,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin:  Alignment.topCenter,
                  end:    Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.6),
                  ],
                ),
              ),
            ),
          ),

          // Edit hint
          if (isMe && !isUploading)
            Positioned(
              bottom: 12,
              right:  12,
              child:  Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color:        Colors.black54,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.camera_alt, color: Colors.white70, size: 14),
                    SizedBox(width: 4),
                    Text('Change Cover',
                        style: TextStyle(
                            color: Colors.white70, fontSize: 11)),
                  ],
                ),
              ),
            ),

          // Upload progress
          if (isUploading)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFFFFD700)),
                    SizedBox(height: 8),
                    Text('Uploading…',
                        style: TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GradientBg extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin:  Alignment.topLeft,
            end:    Alignment.bottomRight,
            colors: [Color(0xFF2D1B4E), Color(0xFF1A0A2E)],
          ),
        ),
      );
}

class _AvatarWidget extends StatelessWidget {
  final String?      avatarUrl;
  final String?      frameUrl;
  final bool         isMe;
  final bool         isUploading;
  final VoidCallback? onTap;

  const _AvatarWidget({
    required this.avatarUrl,
    required this.frameUrl,
    required this.isMe,
    required this.isUploading,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Gold ring frame
          Container(
            width:  88,
            height: 88,
            decoration: BoxDecoration(
              shape:  BoxShape.circle,
              border: Border.all(color: const Color(0xFFFFD700), width: 3),
              color:  const Color(0xFF2D1B4E),
              image:  avatarUrl != null && !isUploading
                  ? DecorationImage(
                      image: CachedNetworkImageProvider(avatarUrl!),
                      fit:   BoxFit.cover,
                    )
                  : null,
            ),
            child: isUploading
                ? const Center(
                    child: CircularProgressIndicator(
                      color:       Color(0xFFFFD700),
                      strokeWidth: 2,
                    ),
                  )
                : avatarUrl == null
                    ? const Icon(Icons.person, size: 44, color: Colors.white38)
                    : null,
          ),

          // Camera edit button
          if (isMe && !isUploading)
            Positioned(
              bottom: 0,
              right:  0,
              child:  Container(
                width:  26,
                height: 26,
                decoration: BoxDecoration(
                  color:  const Color(0xFFFFD700),
                  shape:  BoxShape.circle,
                  border: Border.all(
                      color: const Color(0xFF0F0A1A), width: 2),
                ),
                child: const Icon(Icons.camera_alt,
                    color: Colors.black, size: 14),
              ),
            ),

          // Online indicator
          Positioned(
            top:   4,
            right: 4,
            child: Container(
              width:  12,
              height: 12,
              decoration: BoxDecoration(
                color:  const Color(0xFF27AE60),
                shape:  BoxShape.circle,
                border: Border.all(
                    color: const Color(0xFF0F0A1A), width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButtons extends StatelessWidget {
  final bool         isFollowing;
  final VoidCallback onFollow;

  const _ActionButtons({
    required this.isFollowing,
    required this.onFollow,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: onFollow,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(
                horizontal: 20, vertical: 9),
            decoration: BoxDecoration(
              color: isFollowing ? Colors.transparent : const Color(0xFFFFD700),
              border: Border.all(
                color: isFollowing
                    ? const Color(0xFF6C3483)
                    : const Color(0xFFFFD700),
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              isFollowing ? 'Following' : 'Follow',
              style: TextStyle(
                color:      isFollowing ? Colors.white70 : Colors.black,
                fontWeight: FontWeight.bold,
                fontSize:   13,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            border:       Border.all(color: const Color(0xFF6C3483)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text('Message',
              style: TextStyle(color: Colors.white70, fontSize: 13)),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;

  const _StatPill({
    required this.label,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      //color: Colors.transparent,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 40),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1035),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF2D1B4E)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  final String       icon;
  final String       label;
  final String       value;
  final Color        color;
  final VoidCallback onTap;

  const _WalletCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color:        const Color(0xFF1A1035),
            borderRadius: BorderRadius.circular(12),
            border:       Border.all(color: const Color(0xFF2D1B4E)),
          ),
          child: Row(
            children: [
              Text(icon, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white54, fontSize: 11)),
                  Text(value,
                      style: TextStyle(
                        color:      color,
                        fontSize:   17,
                        fontWeight: FontWeight.bold,
                      )),
                ],
              ),
            ],
          ),
        ),
      );
}

// ── Stats Sheet ───────────────────────────────────────────────────────────────

class _StatsSheet extends StatelessWidget {
  final AppUser user;
  const _StatsSheet({required this.user});

  String _fmtTime(int hours, int minutes) {
    final totalMins = minutes % 60;
    if (hours == 0) return '${totalMins}m';
    return '${hours}h ${totalMins}m';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color:        Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),

          // Title
          const Row(
            children: [
              Icon(Icons.bar_chart,
                  color: Color(0xFFFFD700), size: 22),
              SizedBox(width: 8),
              Text(
                "Live Stats",
                style: TextStyle(
                  color:      Colors.white,
                  fontSize:   18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Stats grid
          Row(
            children: [
              _StatCard(
                icon:  '🎵',
                label: 'Audio Days',
                value: '${user.audioLiveDays}',
                unit:  'days',
                color: const Color(0xFF9B59B6),
              ),
              const SizedBox(width: 12),
              _StatCard(
                icon:  '🎥',
                label: 'Video Days',
                value: '${user.videoLiveDays}',
                unit:  'days',
                color: const Color(0xFF3498DB),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatCard(
                icon:  '⏱',
                label: 'Total Live Time',
                value: _fmtTime(user.totalLiveHours, user.totalLiveMinutes),
                unit:  '',
                color: const Color(0xFFE74C3C),
              ),
              const SizedBox(width: 12),
              _StatCard(
                icon:  '👥',
                label: 'Followers',
                value: '${user.followerCount}',
                unit:  'people',
                color: const Color(0xFF27AE60),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatCard(
                icon:  '🪙',
                label: 'Coins',
                value: '${user.coinBalance}',
                unit:  '',
                color: const Color(0xFFFFD700),
              ),
              const SizedBox(width: 12),
              _StatCard(
                icon:  '💎',
                label: 'Diamonds',
                value: '${user.diamondBalance}',
                unit:  '',
                color: const Color(0xFF3498DB),
              ),
            ],
          ),

          const SizedBox(height: 8),
          const Text(
            '🏅 A day is counted once you complete 40 mins in a single live session',
            style: TextStyle(color: Colors.white24, fontSize: 10),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final String unit;
  final Color  color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color:        color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(14),
            border:       Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(icon, style: const TextStyle(fontSize: 24)),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  color:      color,
                  fontSize:   22,
                  fontWeight: FontWeight.w400,
                ),
              ),
              if (unit.isNotEmpty)
                Text(unit,
                    style: TextStyle(
                        color:    color.withOpacity(0.7),
                        fontSize: 11)),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                    color: Colors.white54, fontSize: 11),
              ),
            ],
          ),
        ),
      );
}
