import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/features/chats/presentation/chats_screen.dart';
import 'package:voxbuds/features/chats/presentation/conversation_screen.dart';
import 'package:voxbuds/features/chats/presentation/vibe_status_screen.dart';
import 'package:voxbuds/features/contacts/presentation/add_friend_screen.dart';
import 'package:voxbuds/features/contacts/presentation/contacts_screen.dart';
import 'package:voxbuds/features/explore/presentation/artist_screen.dart';
import 'package:voxbuds/features/explore/presentation/explore_screen.dart';
import 'package:voxbuds/features/home/presentation/home_screen.dart';
import 'package:voxbuds/features/library/presentation/create_playlist_screen.dart';
import 'package:voxbuds/features/library/presentation/library_screen.dart';
import 'package:voxbuds/features/library/presentation/playlist_screen.dart';
import 'package:voxbuds/features/onboarding/presentation/onboarding_screen.dart';
import 'package:voxbuds/features/player/presentation/lyrics_screen.dart';
import 'package:voxbuds/features/player/presentation/now_playing_screen.dart';
import 'package:voxbuds/features/player/presentation/queue_screen.dart';
import 'package:voxbuds/features/profile/presentation/profile_screen.dart';
import 'package:voxbuds/features/search/presentation/search_screen.dart';
import 'package:voxbuds/features/sessions/presentation/sessions_screen.dart';
import 'package:voxbuds/features/sessions/presentation/vox_room_screen.dart';
import 'package:voxbuds/features/settings/presentation/settings_screen.dart';
import 'package:voxbuds/features/shell/presentation/vox_shell.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';
import 'package:voxbuds/features/system_states/presentation/system_states_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'voxRoot');

/// Application `GoRouter` wiring the 5-tab React-aligned shell
/// (`Home | Explore | Chats | Library | Sessions`), deep links (`/i/:code`),
/// Vibe Status viewer/composer (`/vibe-status/:who`), auth guard (`/onboarding`),
/// and pushed full-screen routes.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ValueNotifier<int>(0);
  ref.listen<(bool, bool)>(
    userProfileControllerProvider.select(
      (p) => (p.authenticated, p.onboardingComplete),
    ),
    (_, _) => refreshNotifier.value++,
  );

  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final profile = ref.read(userProfileControllerProvider);
      final path = state.uri.path;
      final onAuthRoute = path == '/onboarding' || path.startsWith('/i/');
      if (!profile.authenticated) {
        return onAuthRoute ? null : '/onboarding';
      }
      if (profile.onboardingComplete && path == '/onboarding') {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/onboarding',
        builder: (context, state) => OnboardingScreen(
          initialInviteCode: state.uri.queryParameters['code'],
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/i/:code',
        builder: (context, state) =>
            OnboardingScreen(initialInviteCode: state.pathParameters['code']),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return VoxShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                builder: (context, state) => const ExploreScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/chats',
                builder: (context, state) => const ChatsScreen(),
                routes: [
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'thread/:chatId',
                    builder: (context, state) => ConversationScreen(
                      chatId: state.pathParameters['chatId'] ?? '',
                    ),
                  ),
                ],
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
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'create',
                    builder: (context, state) => const CreatePlaylistScreen(),
                  ),
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'playlist/:playlistId',
                    builder: (context, state) => PlaylistScreen(
                      playlistId: state.pathParameters['playlistId'] ?? 'p1',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/sessions',
                builder: (context, state) => const SessionsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/artist/:artistId',
        builder: (context, state) => ArtistScreen(
          artistId: state.pathParameters['artistId'] ?? 'a1',
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/search',
        builder: (context, state) =>
            SearchScreen(initialQuery: state.uri.queryParameters['q']),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/live',
        redirect: (context, state) => '/sessions',
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/vibe-status/:who',
        builder: (context, state) =>
            VibeStatusScreen(who: state.pathParameters['who'] ?? 'f1'),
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
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/contacts',
        builder: (context, state) => ContactsScreen(
          initialPanel: state.uri.queryParameters['panel'] ?? 'contacts',
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/add-friend',
        builder: (context, state) => const AddFriendScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/vox-room',
        builder: (context, state) =>
            VoxRoomScreen(sessionId: state.uri.queryParameters['id'] ?? ''),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/system-states',
        builder: (context, state) => const SystemStatesScreen(),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refreshNotifier.dispose();
  });
  return router;
});
