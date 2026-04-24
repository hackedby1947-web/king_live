import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../api/reel_api.dart';
import '../bloc/reel_bloc.dart';
import '../../../core/di/injection.dart';
import '../../newsfeed/newsfeed_screen.dart';
import 'reels_screen.dart';

class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F0A1A),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1A0A2E),
          automaticallyImplyLeading: false,
          title: const Text('Discover',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          bottom: const TabBar(
            indicatorColor:      Color(0xFF9B59B6),
            labelColor:          Colors.white,
            unselectedLabelColor: Colors.white54,
            tabs: [
              Tab(text: 'Newsfeed'),
              Tab(text: 'Reels 🎬'),
            ],
          ),
        ),
        body: TabBarView(children: [
          const NewsfeedScreen(),
          BlocProvider(
            create: (_) => ReelBloc(api: ReelApi(client: getIt())),
            child: const ReelsScreen(),
          ),
        ]),
      ),
    );
  }
}