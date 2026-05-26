import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dexo_live/core/api/auth_api.dart';
import 'package:dexo_live/core/di/injection.dart';
import 'package:dexo_live/core/models/app_user.dart';
import 'package:dexo_live/features/profile/widgets/followers_sheet.dart';
import 'package:dexo_live/features/reels/api/reel_api.dart';
import 'package:dexo_live/features/reels/bloc/reel_bloc.dart';
import 'package:dexo_live/features/reels/screens/profile_reels_screen.dart';
import 'package:flutter/material.dart';
import '../../../features/level/screens/level_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
//import 'package:king_live/core/api/auth_api.dart';
//import 'package:king_live/core/di/injection.dart';
//import 'package:king_live/core/models/app_user.dart';
//import 'package:king_live/features/profile/widgets/followers_sheet.dart';
//import 'package:king_live/features/reels/screens/profile_reels_screen.dart';
//import 'package:king_live/features/reels/bloc/reel_bloc.dart';
//import 'package:king_live/features/reels/api/reel_api.dart';

import '../bloc/profile_bloc.dart';
import '../../live_room/widgets/chat_overlay.dart' show getLevelStyle;
import '../../auth/bloc/auth_bloc.dart';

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
          backgroundColor: const Color(0xFF0A0415),
          body: RefreshIndicator(
            color:           const Color(0xFFFFD700),
            backgroundColor: const Color(0xFF1A0A2E),
            onRefresh: () async =>
                ctx.read<ProfileBloc>().add(LoadProfileEvent(widget.userId)),
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 280,
                  pinned:         true,
                  backgroundColor: const Color(0xFF0F0A1A),
                  leading: IconButton(
                    icon:      const Icon(Icons.arrow_back_ios, color: Colors.white),
                    onPressed: () => context.pop(),
                  ),
                  actions: [
                    if (state.isMe)
                      IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color:  Colors.black.withOpacity(0.55),
                            shape:  BoxShape.circle,
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Icon(Icons.edit_outlined,
                              color: Colors.white, size: 18),
                        ),
                        onPressed: () => _showEditSheet(ctx, user.bio ?? ''),
                      ),
                    if (state.isMe)
                      PopupMenuButton<String>(
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color:  Colors.black.withOpacity(0.55),
                            shape:  BoxShape.circle,
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Icon(Icons.settings_outlined,
                              color: Colors.white, size: 18),
                        ),
                        color: const Color(0xFF1A0A2E),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(
                                color: Color(0xFF2D1B4E))),
                        onSelected: (val) {
                          if (val == 'bans') {
                            showModalBottomSheet(
                              context:            ctx,
                              isScrollControlled: true,
                              backgroundColor:    Colors.transparent,
                              builder: (_) => const _BannedUsersSheet(),
                            );
                          } else if (val == 'stats') {
                            showModalBottomSheet(
                              context:            ctx,
                              isScrollControlled: true,
                              backgroundColor:    Colors.transparent,
                              builder: (_) => _StatsSheet(user: user),
                            );
                          }
                          else if (val == 'reels') {
                            Navigator.push(
                              ctx,
                              MaterialPageRoute(
                                builder: (_) => BlocProvider(
                                  create: (_) => ReelBloc(
                                      api: ReelApi(client: getIt())),
                                  child: const ProfileReelsScreen(
                                      isMyProfile: true),
                                ),
                              ),
                            );
                          }
                           else if (val == 'privacy') {
                            launchUrl(Uri.parse('https://luxliveapi.nebulaqueststudios.com/privacy-policy'));
                          } else if (val == 'terms') {
                            launchUrl(Uri.parse('https://luxliveapi.nebulaqueststudios.com/terms-conditions'));
                          } else if (val == 'delete_account') {
                            launchUrl(Uri.parse('https://luxliveapi.nebulaqueststudios.com/delete-account'));
                          } else if (val == 'logout') {
                            showDialog(
                              context: ctx,
                              builder: (_) => AlertDialog(
                                backgroundColor: const Color(0xFF1A0A2E),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: const BorderSide(
                                        color: Color(0xFF2D1B4E))),
                                title: const Text('Logout?',
                                    style: TextStyle(color: Colors.white)),
                                content: const Text(
                                    'Are you sure you want to logout?',
                                    style: TextStyle(color: Colors.white60)),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Cancel',
                                        style: TextStyle(color: Colors.white54)),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFFE74C3C)),
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      ctx.read<AuthBloc>().add(LogoutEvent());
                                    },
                                    child: const Text('Logout'),
                                  ),
                                ],
                              ),
                            );
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'stats',
                            child: Row(children: [
                              Icon(Icons.bar_chart,
                                  color: Color(0xFFFFD700), size: 18),
                              SizedBox(width: 10),
                              Text('My Stats',
                                  style: TextStyle(color: Colors.white)),
                            ]),
                          ),
                          const PopupMenuItem(
                            value: 'reels',
                            child: Row(children: [
                              Icon(Icons.video_library_outlined,
                                  color: Color(0xFF9B59B6), size: 18),
                              SizedBox(width: 10),
                              Text('My Reels',
                                  style: TextStyle(color: Colors.white)),
                            ]),
                          ),
                          const PopupMenuItem(
                            value: 'bans',
                            child: Row(children: [
                              Icon(Icons.block,
                                  color: Colors.orange, size: 18),
                              SizedBox(width: 10),
                              Text('Banned Users',
                                  style: TextStyle(color: Colors.white)),
                            ]),
                          ),
                          const PopupMenuItem(
                            value: 'privacy',
                            child: Row(children: [
                              Icon(Icons.privacy_tip_outlined,
                                  color: Color(0xFF9B59B6), size: 18),
                              SizedBox(width: 10),
                              Text('Privacy Policy',
                                  style: TextStyle(color: Colors.white)),
                            ]),
                          ),
                          const PopupMenuItem(
                            value: 'terms',
                            child: Row(children: [
                              Icon(Icons.description_outlined,
                                  color: Color(0xFF9B59B6), size: 18),
                              SizedBox(width: 10),
                              Text('Terms & Conditions',
                                  style: TextStyle(color: Colors.white)),
                            ]),
                          ),
                          const PopupMenuItem(
                            value: 'logout',
                            child: Row(children: [
                              Icon(Icons.logout,
                                  color: Color(0xFFE74C3C), size: 18),
                              SizedBox(width: 10),
                              Text('Logout',
                                  style: TextStyle(color: Color(0xFFE74C3C))),
                            ]),
                          ),
                          const PopupMenuItem(
                            value: 'delete_account',
                            child: Row(children: [
                              Icon(Icons.delete_forever,
                                  color: Color(0xFFE74C3C), size: 18),
                              SizedBox(width: 10),
                              Text('Delete Account',
                                  style: TextStyle(color: Color(0xFFE74C3C))),
                            ]),
                          ),
                        ],
                      ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      children: [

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
                      const SizedBox(height: 12),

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
                                if (state.isMe) ...[
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => _editDisplayName(ctx, user.displayName ?? user.username),
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color:  Colors.black.withOpacity(0.45),
                                        shape:  BoxShape.circle,
                                        border: Border.all(color: Colors.white24),
                                      ),
                                      child: const Icon(Icons.edit,
                                          color: Colors.white, size: 12),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text('ID: ${user.id + 100000}',
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 13)),
                            if (user.bio != null && user.bio!.isNotEmpty) ...[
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
                            _LevelBadge(level: user.level),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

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

                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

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

                      const Divider(color: Color(0xFF2D1B4E), height: 1),
                      const SizedBox(height: 20),

                      // ── Quick action buttons ─────────────────────────
                      if (state.isMe)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: _QuickActions(user: user),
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

  void _editDisplayName(BuildContext ctx, String current) {
    final ctrl = TextEditingController(text: current);
    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A0A2E),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF2D1B4E))),
        title: const Text('Edit Display Name',
            style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          autofocus:  true,
          maxLength:  30,
          style:      const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText:     'Your display name',
            hintStyle:    TextStyle(color: Colors.white38),
            counterStyle: TextStyle(color: Colors.white24),
            enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF6C3483))),
            focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFFFFD700))),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isNotEmpty) {
                ctx.read<ProfileBloc>()
                    .add(UpdateDisplayNameEvent(name));
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickImage(BuildContext ctx, String field) async {
    final source = await _showSourcePicker(ctx);
    if (source == null) return;

    final xf = await _picker.pickImage(
      source:    source,
      maxWidth:  field == 'cover' ? 1920 : 800,
      maxHeight: field == 'cover' ? 1080 : 800,
    );
    if (xf == null) return;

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
          coverUrl != null && coverUrl!.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl:   coverUrl!,
                  fit:        BoxFit.cover,
                  errorWidget: (_, __, ___) => _GradientBg(),
                )
              : _GradientBg(),
          Positioned(
            bottom: 0, left: 0, right: 0, height: 60,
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
          if (isMe && !isUploading)
            Positioned(
              bottom: 12, right: 12,
              child: Container(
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
                        style: TextStyle(color: Colors.white70, fontSize: 11)),
                  ],
                ),
              ),
            ),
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
          Container(
            width:  88, height: 88,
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
                      color: Color(0xFFFFD700), strokeWidth: 2))
                : avatarUrl == null
                    ? const Icon(Icons.person, size: 44, color: Colors.white38)
                    : null,
          ),
          if (isMe && !isUploading)
            Positioned(
              bottom: 0, right: 0,
              child: Container(
                width: 26, height: 26,
                decoration: BoxDecoration(
                  color:  const Color(0xFFFFD700),
                  shape:  BoxShape.circle,
                  border: Border.all(color: const Color(0xFF0F0A1A), width: 2),
                ),
                child: const Icon(Icons.camera_alt, color: Colors.black, size: 14),
              ),
            ),
          Positioned(
            top: 4, right: 4,
            child: Container(
              width: 12, height: 12,
              decoration: BoxDecoration(
                color:  const Color(0xFF27AE60),
                shape:  BoxShape.circle,
                border: Border.all(color: const Color(0xFF0F0A1A), width: 2),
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

  const _ActionButtons({required this.isFollowing, required this.onFollow});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: onFollow,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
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

// ── Level badge ──────────────────────────────────────────────────────────────

class _LevelBadge extends StatelessWidget {
  final int level;
  const _LevelBadge({required this.level});

  @override
  Widget build(BuildContext context) {
    final style = getLevelStyle(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color:        style.badgeBg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color:      style.badgeBg.withOpacity(0.4),
            blurRadius: 8,
            spreadRadius: 0,
          ),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (style.emoji != null)
          Text(style.emoji!, style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 5),
        Text(
          'Level $level',
          style: TextStyle(
            color:      style.badgeText,
            fontSize:   12,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
      ]),
    );
  }
}

// ── Stat card ─────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String     label;
  final String     value;
  final IconData   icon;
  final Color      color;
  final VoidCallback? onTap;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end:   Alignment.bottomRight,
            colors: [
              color.withOpacity(0.15),
              color.withOpacity(0.05),
            ],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color:  color.withOpacity(0.15),
              shape:  BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(
              color:      color,
              fontSize:   18,
              fontWeight: FontWeight.bold,
            )),
            Text(label, style: const TextStyle(
              color:    Colors.white38,
              fontSize: 11,
            )),
          ]),
        ]),
      ),
    ),
  );
}

// ── Quick action buttons ─────────────────────────────────────────────────────

class _QuickActions extends StatelessWidget {
  final dynamic user;
  const _QuickActions({required this.user});

  @override
  Widget build(BuildContext context) {
    final items = [
      _QItem(Icons.emoji_events_rounded,  'Level',        const Color(0xFFFFD700), () => context.push('/level')),
      _QItem(Icons.card_giftcard_rounded,  'Daily Reward', const Color(0xFF27AE60), () => context.push('/daily-reward')),
      _QItem(Icons.live_tv_rounded,        'My Lives',     const Color(0xFFE91E8C), () => context.push('/my-lives')),
      _QItem(Icons.storefront_rounded,     'Shop',         const Color(0xFF3498DB), () => context.push('/shop')),
      _QItem(Icons.receipt_long_rounded,   'Transactions', const Color(0xFFE67E22), () => context.push('/transactions')),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Quick Actions', style: TextStyle(
          color: Colors.white70, fontSize: 13,
          fontWeight: FontWeight.w600, letterSpacing: 0.5)),
      const SizedBox(height: 12),
      Row(children: items.take(3).map((it) =>
        Expanded(child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child: _ActionBtn(item: it),
        ))).toList()),
      const SizedBox(height: 8),
      Row(children: [
        ...items.skip(3).map((it) =>
          Expanded(child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _ActionBtn(item: it),
          ))),
        const Expanded(child: SizedBox()), // spacer for 3rd slot
      ]),
    ]);
  }
}

class _QItem {
  final IconData     icon;
  final String       label;
  final Color        color;
  final VoidCallback onTap;
  const _QItem(this.icon, this.label, this.color, this.onTap);
}

class _ActionBtn extends StatelessWidget {
  final _QItem item;
  const _ActionBtn({required this.item});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: item.onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end:   Alignment.bottomRight,
          colors: [
            item.color.withOpacity(0.18),
            item.color.withOpacity(0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: item.color.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color:      item.color.withOpacity(0.08),
            blurRadius: 8,
            offset:     const Offset(0, 2),
          ),
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color:  item.color.withOpacity(0.15),
            shape:  BoxShape.circle,
            border: Border.all(color: item.color.withOpacity(0.3)),
          ),
          child: Icon(item.icon, color: item.color, size: 20),
        ),
        const SizedBox(height: 8),
        Text(item.label,
          style: TextStyle(
            color:      item.color,
            fontSize:   10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ]),
    ),
  );
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;

  const _StatPill({required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 40),
          decoration: BoxDecoration(
            color:        const Color(0xFF1A1035),
            borderRadius: BorderRadius.circular(12),
            border:       Border.all(color: const Color(0xFF2D1B4E)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(value,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 17,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 11)),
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
    required this.icon, required this.label, required this.value,
    required this.color, required this.onTap,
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
                          color: color, fontSize: 17,
                          fontWeight: FontWeight.bold)),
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
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
                color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          const Row(
            children: [
              Icon(Icons.bar_chart, color: Color(0xFFFFD700), size: 22),
              SizedBox(width: 8),
              Text('Live Stats',
                  style: TextStyle(
                      color: Colors.white, fontSize: 18,
                      fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _StatItem(
                icon: '🎵', label: 'Audio Days',
                value: '${user.audioLiveDays}', unit: 'days',
                color: const Color(0xFF9B59B6),
              ),
              const SizedBox(width: 12),
              _StatItem(
                icon: '🎥', label: 'Video Days',
                value: '${user.videoLiveDays}', unit: 'days',
                color: const Color(0xFF3498DB),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatItem(
                icon: '⏱', label: 'Total Live Time',
                value: _fmtTime(user.totalLiveHours, user.totalLiveMinutes),
                unit: '', color: const Color(0xFFE74C3C),
              ),
              const SizedBox(width: 12),
              _StatItem(
                icon: '👥', label: 'Followers',
                value: '${user.followerCount}', unit: 'people',
                color: const Color(0xFF27AE60),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatItem(
                icon: '🪙', label: 'Coins',
                value: '${user.coinBalance}', unit: '',
                color: const Color(0xFFFFD700),
              ),
              const SizedBox(width: 12),
              _StatItem(
                icon: '💎', label: 'Diamonds',
                value: '${user.diamondBalance}', unit: '',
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

class _StatItem extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final String unit;
  final Color  color;

  const _StatItem({
    required this.icon, required this.label, required this.value,
    required this.unit, required this.color,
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
              Text(value,
                  style: TextStyle(
                      color: color, fontSize: 22,
                      fontWeight: FontWeight.w400)),
              if (unit.isNotEmpty)
                Text(unit,
                    style: TextStyle(
                        color: color.withOpacity(0.7), fontSize: 11)),
              const SizedBox(height: 4),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 11)),
            ],
          ),
        ),
      );
}

// ── Banned Users Sheet ────────────────────────────────────────────────────────

class _BannedUsersSheet extends StatefulWidget {
  const _BannedUsersSheet();

  @override
  State<_BannedUsersSheet> createState() => _BannedUsersSheetState();
}

class _BannedUsersSheetState extends State<_BannedUsersSheet> {
  final _api   = getIt<AuthApi>();
  List<dynamic> _bans    = [];
  bool          _loading = true;
  final Set<int> _unbanning = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bans = await _api.getMyBannedUsers();
      setState(() { _bans = bans; _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _unban(int userId) async {
    setState(() => _unbanning.add(userId));
    try {
      await _api.unbanUser(userId.toString());
      setState(() => _bans.removeWhere((b) => b['user_id'] == userId));
    } catch (_) {}
    setState(() => _unbanning.remove(userId));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.65,
      decoration: const BoxDecoration(
        color:        Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2)),
          ),
          const Text('Banned Users',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Divider(color: Colors.white12),
          Expanded(child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                      color: Color(0xFFFFD700)))
              : _bans.isEmpty
                  ? const Center(
                      child: Text('No banned users',
                          style: TextStyle(
                              color: Colors.white38, fontSize: 14)))
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      itemCount:   _bans.length,
                      separatorBuilder: (_, __) =>
                          const Divider(color: Colors.white10, height: 1),
                      itemBuilder: (_, i) {
                        final b         = _bans[i] as Map<String, dynamic>;
                        final userId    = b['user_id'] as int;
                        final username  = b['username']     as String? ?? '';
                        final dispName  = b['display_name'] as String?;
                        final avatarUrl = b['avatar_url']   as String?;
                        final level     = b['level']        as int? ?? 1;
                        final roomId    = b['room_id']      as String?;
                        final isUnbanning = _unbanning.contains(userId);

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          leading: CircleAvatar(
                            radius:          22,
                            backgroundColor: const Color(0xFF2D1B4E),
                            backgroundImage: avatarUrl != null
                                ? CachedNetworkImageProvider(avatarUrl)
                                : null,
                            child: avatarUrl == null
                                ? Text(
                                    username.isNotEmpty
                                        ? username[0].toUpperCase()
                                        : '?',
                                    style: const TextStyle(
                                        color: Colors.white))
                                : null,
                          ),
                          title: Text(
                            dispName ?? username,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13),
                          ),
                          subtitle: Text(
                            roomId != null
                                ? 'Room ban'
                                : 'Banned',
                            style: const TextStyle(
                                color: Colors.white38, fontSize: 11),
                          ),
                          trailing: isUnbanning
                              ? const SizedBox(
                                  width: 20, height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFFFFD700)))
                              : GestureDetector(
                                  onTap: () => _unban(userId),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.white10,
                                      borderRadius:
                                          BorderRadius.circular(14),
                                      border: Border.all(
                                          color: Colors.white24),
                                    ),
                                    child: const Text('Unban',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12)),
                                  ),
                                ),
                        );
                      },
                    )),
        ],
      ),
    );
  }
}