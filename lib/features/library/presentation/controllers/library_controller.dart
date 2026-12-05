import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/backend/supabase_backend_service.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

/// Filter category in the Library tab.
enum LibraryTabFilter {
  /// User & collaborative playlists.
  playlists('Playlists'),

  /// Saved albums.
  albums('Albums'),

  /// Followed artists.
  artists('Artists'),

  /// Subscribed podcasts.
  podcasts('Podcasts'),

  /// Offline downloads.
  downloads('Downloads');

  new(this.label);

  /// User-facing label.
  final String label;
}

/// Sort options on the Library overview.
enum LibrarySortOption {
  /// Recently updated first.
  recent('Recent'),

  /// Alphabetical title sort.
  alphabetical('Alphabetical'),

  /// Grouped by creator.
  creator('Creator');

  new(this.label);

  /// User-facing label.
  final String label;
}

/// Playlist view sort modes.
enum PlaylistSortOption {
  /// User custom drag order.
  custom('Custom order'),

  /// Alphabetical by track title.
  title('Title'),

  /// Alphabetical by artist name.
  artist('Artist'),

  /// Alphabetical by album title.
  album('Album'),

  /// Shortest to longest duration.
  duration('Duration');

  new(this.label);

  /// User-facing label.
  final String label;
}

/// Editable Library & Playlist collection state.
@immutable
class LibraryState {
  /// Creates a [LibraryState].
  const new({
    required this.playlists,
    required this.activeTab,
    required this.isGrid,
    required this.sort,
  });

  /// Mutable copy of playlists supporting reorder, add, remove, and offline toggle.
  final List<Playlist> playlists;

  /// Active filter pill.
  final LibraryTabFilter activeTab;

  /// Grid vs editorial list toggle.
  final bool isGrid;

  /// Active sort mode.
  final LibrarySortOption sort;

  /// Looks up a playlist by id (`liked` is synthesized on screen from `PlayerState`).
  Playlist? byId(String id) {
    for (final playlist in playlists) {
      if (playlist.id == id) return playlist;
    }
    return null;
  }

  /// Returns a copy with updated fields.
  LibraryState copyWith({
    List<Playlist>? playlists,
    LibraryTabFilter? activeTab,
    bool? isGrid,
    LibrarySortOption? sort,
  }) {
    return LibraryState(
      playlists: playlists ?? this.playlists,
      activeTab: activeTab ?? this.activeTab,
      isGrid: isGrid ?? this.isGrid,
      sort: sort ?? this.sort,
    );
  }
}

/// Library collection state provider.
final libraryControllerProvider =
    NotifierProvider<LibraryController, LibraryState>(LibraryController.new);

/// Manages Library filtering, sorting, and playlist edits.
class LibraryController extends Notifier<LibraryState> {
  @override
  LibraryState build() {
    final catalog = ref.read(catalogRepositoryProvider);
    if (!isFlutterTestEnv) {
      unawaited(_hydrateFromBackend(catalog.playlists));
    }
    return LibraryState(
      playlists: catalog.playlists,
      activeTab: LibraryTabFilter.playlists,
      isGrid: false,
      sort: LibrarySortOption.recent,
    );
  }

  Future<void> _hydrateFromBackend(List<Playlist> starter) async {
    final backend = ref.read(supabaseBackendProvider);
    if (!backend.isReady) return;
    var remote = await backend.fetchPlaylists();
    if (!ref.mounted) return;
    if (remote == null || remote.isEmpty) {
      await backend.seedStarterDataIfEmpty(starterPlaylists: starter);
      for (final playlist in starter) {
        await backend.syncPlaylist(playlist);
      }
      remote = await backend.fetchPlaylists();
      if (!ref.mounted) return;
    }
    if (remote != null && remote.isNotEmpty) {
      state = state.copyWith(playlists: remote);
    }
  }

  /// Selects Library filter tab.
  void setTab(LibraryTabFilter tab) {
    state = state.copyWith(activeTab: tab);
  }

  /// Cycles through [LibrarySortOption] values.
  void cycleSort() {
    const values = LibrarySortOption.values;
    final next = values[(values.indexOf(state.sort) + 1) % values.length];
    state = state.copyWith(sort: next);
  }

  /// Toggles list/grid presentation.
  void toggleViewMode() {
    state = state.copyWith(isGrid: !state.isGrid);
  }

  /// Toggles offline download status on [playlistId].
  void toggleDownload(String playlistId) {
    Playlist? synced;
    final updated = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      synced = p.copyWith(downloaded: !p.downloaded);
      return synced!;
    }).toList();
    state = state.copyWith(playlists: updated);
    if (synced != null) {
      unawaited(ref.read(supabaseBackendProvider).syncPlaylist(synced!));
    }
  }

  /// Adds [songId] to [playlistId] if not already present.
  void addSongToPlaylist(String playlistId, String songId) {
    Playlist? synced;
    final updated = state.playlists.map((p) {
      if (p.id != playlistId || p.songIds.contains(songId)) return p;
      synced = p.copyWith(songIds: [...p.songIds, songId]);
      return synced!;
    }).toList();
    state = state.copyWith(playlists: updated);
    if (synced != null) {
      unawaited(ref.read(supabaseBackendProvider).syncPlaylist(synced!));
    }
  }

  /// Removes a set of [songIds] from [playlistId].
  void removeSongsFromPlaylist(String playlistId, Set<String> songIds) {
    Playlist? synced;
    final updated = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      synced = p.copyWith(
        songIds: p.songIds.where((id) => !songIds.contains(id)).toList(),
      );
      return synced!;
    }).toList();
    state = state.copyWith(playlists: updated);
    if (synced != null) {
      unawaited(ref.read(supabaseBackendProvider).syncPlaylist(synced!));
    }
  }

  /// Adds a newly created playlist to Library and returns it.
  Playlist createPlaylist({
    required String title,
    required PlaylistPrivacy privacy,
    required List<CrewIdentity> crewColors,
    required int shapeIndex,
  }) {
    final cleanTitle = title.trim().isEmpty ? 'My playlist' : title.trim();
    final created = Playlist(
      id: 'p_custom_${DateTime.now().millisecondsSinceEpoch}',
      title: cleanTitle,
      description: 'Created by you · ${privacy.label}',
      crewColors: crewColors,
      shapeIndex: shapeIndex,
      songIds: const ['s1', 's10'],
      ownerId: 'me',
      collaboratorIds: privacy == PlaylistPrivacy.friendsOnly
          ? const ['f1', 'f2']
          : const [],
      privacy: privacy,
      updatedLabel: 'just now',
    );
    state = state.copyWith(playlists: [created, ...state.playlists]);
    unawaited(ref.read(supabaseBackendProvider).syncPlaylist(created));
    return created;
  }

  /// Reorders tracks inside [playlistId] (`newIndex` pre-adjusted by `onReorderItem`).
  void reorderPlaylistTrack(String playlistId, int oldIndex, int newIndex) {
    Playlist? synced;
    final updated = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      final nextIds = [...p.songIds];
      final moved = nextIds.removeAt(oldIndex);
      nextIds.insert(newIndex.clamp(0, nextIds.length), moved);
      synced = p.copyWith(songIds: nextIds);
      return synced!;
    }).toList();
    state = state.copyWith(playlists: updated);
    if (synced != null) {
      unawaited(ref.read(supabaseBackendProvider).syncPlaylist(synced!));
    }
  }
}
