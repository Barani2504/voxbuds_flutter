import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/features/chats/presentation/chats_placeholder_screen.dart';
import 'package:voxbuds/features/home/presentation/home_placeholder_screen.dart';
import 'package:voxbuds/features/library/presentation/library_screen.dart';
import 'package:voxbuds/features/library/presentation/playlist_screen.dart';
import 'package:voxbuds/features/player/presentation/lyrics_screen.dart';
import 'package:voxbuds/features/player/presentation/now_playing_screen.dart';
import 'package:voxbuds/features/player/presentation/queue_screen.dart';
import 'package:voxbuds/features/search/presentation/search_screen.dart';
import 'package:voxbuds/features/sessions/presentation/sessions_placeholder_screen.dart';
import 'package:voxbuds/features/shell/presentation/vox_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'voxRoot');

/// Application `GoRouter` wiring the 5-tab Listening Room shell and full-screen routes.
final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return VoxShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomePlaceholderScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/search',
                builder: (context, state) => const SearchScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/live',
                builder: (context, state) => const SessionsPlaceholderScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/chats',
                builder: (context, state) => const ChatsPlaceholderScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (context, state) => const LibraryScreen(),
                routes: [
                  GoRoute(
                    path: 'playlist/:playlistId',
                    builder: (context, state) => PlaylistScreen(
                      playlistId: state.pathParameters['playlistId'] ?? 'p1',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/now-playing',
        builder: (context, state) => const NowPlayingScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/lyrics',
        builder: (context, state) => const LyricsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/queue',
        builder: (context, state) => const QueueScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
