import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  const LibraryTabFilter(this.label);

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

  const LibrarySortOption(this.label);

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

  const PlaylistSortOption(this.label);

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
    return LibraryState(
      playlists: catalog.playlists,
      activeTab: LibraryTabFilter.playlists,
      isGrid: false,
      sort: LibrarySortOption.recent,
    );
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
    final updated = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      return p.copyWith(downloaded: !p.downloaded);
    }).toList();
    state = state.copyWith(playlists: updated);
  }

  /// Adds [songId] to [playlistId] if not already present.
  void addSongToPlaylist(String playlistId, String songId) {
    final updated = state.playlists.map((p) {
      if (p.id != playlistId || p.songIds.contains(songId)) return p;
      return p.copyWith(songIds: [...p.songIds, songId]);
    }).toList();
    state = state.copyWith(playlists: updated);
  }

  /// Removes a set of [songIds] from [playlistId].
  void removeSongsFromPlaylist(String playlistId, Set<String> songIds) {
    final updated = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      return p.copyWith(
        songIds: p.songIds.where((id) => !songIds.contains(id)).toList(),
      );
    }).toList();
    state = state.copyWith(playlists: updated);
  }

  /// Reorders tracks inside [playlistId].
  void reorderPlaylistTrack(String playlistId, int oldIndex, int newIndex) {
    final updated = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      final nextIds = [...p.songIds];
      var target = newIndex;
      if (target > oldIndex) target -= 1;
      final moved = nextIds.removeAt(oldIndex);
      nextIds.insert(target, moved);
      return p.copyWith(songIds: nextIds);
    }).toList();
    state = state.copyWith(playlists: updated);
  }
}
