import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:king_live/core/api/api_client.dart';
import 'package:king_live/features/profile/bloc/profile_bloc.dart';
import '../../../core/api/auth_api.dart';
import '../../../core/models/app_user.dart';

class FollowersSheet extends StatefulWidget {
  final List<AppUser> users;
  final bool isFollowers; // true = followers list, false = following list
  //final AuthApi authApi;

  const FollowersSheet({
    super.key,
    required this.users,
    required this.isFollowers,
    //required this.authApi,
  });

  @override
  State<FollowersSheet> createState() => _FollowersSheetState();
}

class _FollowersSheetState extends State<FollowersSheet> {
  //final AuthApi _authApi = AuthApi();

  Set<int> loadingUsers = {};

  int displayId(int id) => 100000 + id;

  Future<void> _follow(int id) async {
  context.read<ProfileBloc>().add(
  ToggleFollowEvent(
    targetUserId: id,
    isFollowing: widget.isFollowers ? false : true,
  ),
);
}

  Future<void> _unfollow(int id) async {
  context.read<ProfileBloc>().add(
    ToggleFollowEvent(
    targetUserId: id,
    isFollowing: widget.isFollowers ? false : true,
  ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 500,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Color.fromARGB(255, 109, 11, 237),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),

          /// drag bar
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[700],
              borderRadius: BorderRadius.circular(10),
            ),
          ),

          const SizedBox(height: 20),

          Text(
            widget.isFollowers ? "Followers" : "Following",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          Expanded(
            child: ListView.builder(
              itemCount: widget.users.length,
              itemBuilder: (_, i) {
                final u = widget.users[i];

                final isLoading = loadingUsers.contains(u.id);

                return ListTile(
                  leading: CircleAvatar(
                    backgroundImage: NetworkImage(u.avatarUrl ?? ""),
                  ),

                  title: Text(
                    u.username ?? "",
                    style: const TextStyle(color: Colors.white),
                  ),

                  subtitle: Text(
                    "ID: ${displayId(u.id)}",
                    style: const TextStyle(color: Colors.grey),
                  ),

                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.isFollowers
                          ? Colors.pink
                          : Colors.red,
                    ),
                    onPressed: isLoading
                        ? null
                        : () {
                            if (widget.isFollowers) {
                              _follow(u.id);
                            } else {
                              _unfollow(u.id);
                            }
                          },
                    child: isLoading
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            widget.isFollowers
                                ? "Follow Back"
                                : "Unfollow",
                          ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}