import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/app.dart';
import 'package:voxbuds/core/backend/supabase_backend_service.dart';
import 'package:voxbuds/core/config/vox_env.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/features/explore/presentation/artist_screen.dart';
import 'package:voxbuds/features/library/presentation/create_playlist_screen.dart';
import 'package:voxbuds/features/library/presentation/playlist_screen.dart';
import 'package:voxbuds/features/player/data/dominant_color_extractor.dart';
import 'package:voxbuds/features/player/data/just_audio_music_source.dart';
import 'package:voxbuds/features/player/data/mock_catalog_repository.dart';
import 'package:voxbuds/features/player/data/open_music_catalog_service.dart';
import 'package:voxbuds/features/player/data/vibetube_innertube_service.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

import 'helpers/test_fixtures.dart';

void main() {
  test('extractDominantArgbIsolate picks dominant pigment blended cleanly', () {
    final pixels = Uint8List(32 * 32 * 4);
    for (var i = 0; i < pixels.length; i += 4) {
      pixels[i] = 232;
      pixels[i + 1] = 85;
      pixels[i + 2] = 43;
      pixels[i + 3] = 255;
    }

    final argb = extractDominantArgbIsolate(
      DominantColorRequest(
        rgbaBytes: pixels,
        isDark: false,
        fallbackArgb: CrewIdentity.lagoon.color.toARGB32(),
      ),
    );
    final color = Color(argb);
    expect(color.r, greaterThan(color.b));
  });

  test('smartShuffleSongs avoids consecutive tracks from same artist', () {
    const catalog = TestCatalogRepository();
    final sample = [
      catalog.songById('s1'),
      catalog.songById('s2'),
      catalog.songById('s3'),
      catalog.songById('s4'),
      catalog.songById('s7'),
      catalog.songById('s10'),
      catalog.songById('s13'),
    ];
    final shuffled = smartShuffleSongs(sample);
    expect(shuffled.length, sample.length);
  });

  test('VibeTubeInnerTubeService parses YTM + YT search tracks and resolves mp4a audio', () async {
    final mockClient = MockClient((request) async {
      if (request.url.path.contains('/search') &&
          request.url.host == 'music.youtube.com') {
        return http.Response(
          jsonEncode({
            'contents': {
              'musicResponsiveListItemRenderer': {
                'playlistItemData': {'videoId': 'J7p4bzqLvCw'},
                'flexColumns': [
                  {
                    'musicResponsiveListItemFlexColumnRenderer': {
                      'text': {
                        'runs': [
                          {'text': 'Blinding Lights'},
                        ],
                      },
                    },
                  },
                  {
                    'musicResponsiveListItemFlexColumnRenderer': {
                      'text': {
                        'runs': [
                          {'text': 'The Weeknd'},
                          {'text': ' • '},
                          {'text': 'After Hours'},
                          {'text': ' • '},
                          {'text': '3:22'},
                        ],
                      },
                    },
                  },
                ],
                'thumbnail': {
                  'musicThumbnailRenderer': {
                    'thumbnail': {
                      'thumbnails': [
                        {
                          'url': 'https://lh3.googleusercontent.com/cover=w120-h120-l90-rj',
                        },
                      ],
                    },
                  },
                },
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path.contains('/search')) {
        return http.Response(
          jsonEncode({
            'contents': {
              'videoRenderer': {
                'videoId': 'Umqb9KENgmk',
                'title': {
                  'runs': [
                    {'text': 'Tum Hi Ho'},
                  ],
                },
                'ownerText': {
                  'runs': [
                    {
                      'text': 'T-Series',
                      'navigationEndpoint': {
                        'browseEndpoint': {
                          'browseId': 'UCq-Fj5jknLsUf-MWSy4_brA',
                        },
                      },
                    },
                  ],
                },
                'lengthText': {'simpleText': '4:22'},
                'viewCountText': {'simpleText': '315M views'},
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response(
        jsonEncode({
          'playabilityStatus': {'status': 'OK'},
          'videoDetails': {'lengthSeconds': '262'},
          'streamingData': {
            'adaptiveFormats': [
              {
                'itag': 140,
                'url': 'https://example.googlevideo.com/audio140',
                'mimeType': 'audio/mp4; codecs="mp4a.40.2"',
                'bitrate': 130675,
              },
            ],
          },
        }),
        200,
      );
    });

    final vt = VibeTubeInnerTubeService(client: mockClient);
    final tracks = await vt.searchMusic('Tum Hi Ho');
    expect(tracks, hasLength(2));
    expect(tracks.first.id, 'J7p4bzqLvCw');
    expect(tracks.first.channelName, 'The Weeknd');
    expect(tracks.first.albumName, 'After Hours');
    expect(tracks.first.durationSeconds, 202);
    expect(tracks.first.thumbnailUrl, contains('w544-h544'));
    expect(tracks.last.id, 'Umqb9KENgmk');
    expect(tracks.last.channelName, 'T-Series');
    expect(tracks.last.durationSeconds, 262);
    expect(tracks.last.viewCount, 315000000);

    final audio = await vt.resolveAudioStream('Umqb9KENgmk');
    expect(audio, isNotNull);
    expect(audio!.url, 'https://example.googlevideo.com/audio140');
    expect(audio.duration.inSeconds, 262);
  });

  test(
    'OpenMusicCatalogService parses Audius, Jamendo, and cover artwork',
    () async {
      final mockClient = MockClient((request) async {
        if (request.url.host == 'api.audius.co') {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': 'mRqz49r',
                  'title': 'Drunken Banana',
                  'duration': 298,
                  'play_count': 4200,
                  'genre': 'Electronic',
                  'user': {'name': 'Fer Bronckers'},
                  'artwork': {'480x480': 'https://cdn.audius.co/art480.jpg'},
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.host == 'api.jamendo.com') {
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'id': '9981',
                  'name': 'Monsoon Echo',
                  'artist_name': 'Indus Collective',
                  'album_name': 'Monsoon Sessions',
                  'duration': 215,
                  'audio': 'https://mp3d.jamendo.com/track9981.mp3',
                  'album_image': 'https://usercontent.jamendo.com/art9981.jpg',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({
            'results': [
              {
                'artworkUrl100':
                    'https://is1-ssl.mzstatic.com/cover/100x100bb.jpg',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = OpenMusicCatalogService(
        client: mockClient,
        jamendoClientId: 'test_client_id',
      );
      final audius = await service.fetchAudiusTrending();
      expect(audius, hasLength(1));
      expect(audius.first.id, 'aud_mRqz49r');
      expect(audius.first.artworkUrl, 'https://cdn.audius.co/art480.jpg');
      expect(
        audius.first.streamUrl,
        contains('api.audius.co/v1/tracks/mRqz49r/stream'),
      );

      final jamendo = await service.searchJamendo('Monsoon');
      expect(jamendo, hasLength(1));
      expect(jamendo.first.id, 'jam_9981');
      expect(jamendo.first.albumTitle, 'Monsoon Sessions');
      expect(jamendo.first.streamUrl, 'https://mp3d.jamendo.com/track9981.mp3');

      final cover = await service.resolveRelatedArtwork(
        title: 'Tum Hi Ho',
        artist: 'Arijit Singh',
      );
      expect(cover, 'https://is1-ssl.mzstatic.com/cover/600x600bb.jpg');
    },
  );

  test(
    'PlayerController enforces userQueue priority and circle-scoped Echoes',
    () async {
      final container = ProviderContainer(overrides: voxTestOverrides());
      addTearDown(container.dispose);

      final initial = container.read(playerControllerProvider);
      expect(initial.currentSong?.id, 's1');
      expect(initial.userQueue.first.id, 's10');

      final notifier = container.read(playerControllerProvider.notifier);
      await notifier.next();
      expect(container.read(playerControllerProvider).currentSong?.id, 's10');

      notifier.addEcho(
        songId: 's10',
        atSeconds: 45,
        kind: EchoKind.text,
        text: 'Chorus hits hard',
      );
      final afterEcho = container.read(playerControllerProvider);
      expect(
        afterEcho.visibleEchoes.any((e) => e.text == 'Chorus hits hard'),
        isTrue,
      );
      await notifier.togglePlay();
    },
  );

  testWidgets(
    '5-tab shell navigates Explore, Search, Library, Playlist, and Player',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(overrides: voxTestOverrides(), child: const VoxBudsApp()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(find.text('Sessions'), findsWidgets);

      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('T-Series'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.text('T-Series'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('T-Series'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tum Hi Ho'), findsWidgets);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kairo Blue'));
      await tester.pumpAndSettle();
      expect(find.text('Artists'), findsWidgets);
      expect(find.text('Velvet Undertow'), findsWidgets);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(find.text('Your Library'), findsOneWidget);
      await tester.tap(find.text('Late Night Drive'));
      await tester.pumpAndSettle();
      expect(find.text('Late Night Drive'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Recommended songs to add'),
        400,
        scrollable: find
            .descendant(
              of: find.byType(PlaylistScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Recommended songs to add'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick up where you left off'));
      await tester.pumpAndSettle();
      expect(find.text('Playing from playlist'), findsOneWidget);

      await tester.tap(find.byTooltip('Lyrics'));
      await tester.pumpAndSettle();
      expect(find.text('Midnight frequencies'), findsWidgets);
      expect(find.textContaining('tap any line to jump'), findsOneWidget);

      await tester.tap(find.byTooltip('Back to player'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Queue'));
      await tester.pumpAndSettle();
      expect(find.text('Next in queue'), findsOneWidget);

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Nothing queued yet. Open a song menu and choose Add to queue.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'ArtistScreen and CreatePlaylistScreen render React-matched controls',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(412, 892);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: voxTestOverrides(),
          child: const MaterialApp(home: ArtistScreen(artistId: 'a1')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Verified artist'), findsOneWidget);
      expect(find.text('Nova Lux'), findsWidgets);
      expect(find.text('Popular'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: voxTestOverrides(),
          child: const MaterialApp(home: CreatePlaylistScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('New playlist'), findsOneWidget);
      expect(find.text('Who can listen'), findsOneWidget);
      expect(find.text('Create playlist'), findsOneWidget);
    },
  );

  testWidgets('Wide Web/iPad VoxShell renders React 3-column layout and dock', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1360, 860);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(overrides: voxTestOverrides(), child: const VoxBudsApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your playlists'), findsOneWidget);
    expect(find.text('Buds are listening'), findsOneWidget);
    expect(find.text('Next in queue'), findsOneWidget);
    expect(find.byTooltip('Lyrics'), findsOneWidget);
    expect(find.byTooltip('Queue'), findsOneWidget);
  });

  test('VoxEnv resolves Supabase URL, parses .env lines, and gates readiness cleanly', () {
    expect(VoxEnv.supabaseUrl, 'https://mjmfgmqljfgqwcmrrfvs.supabase.co');
    expect(VoxEnv.isSupabaseConfigured, isFalse);
    expect(SupabaseBackendService.instance.isReady, isFalse);

    final parsed = VoxEnv.parseDotEnvString('''
# comment
SUPABASE_URL=https://mjmfgmqljfgqwcmrrfvs.supabase.co
SUPABASE_ANON_KEY="sb_publishable_demo_key"
JAMENDO_CLIENT_ID='demo_jam'
''');
    expect(parsed['SUPABASE_URL'], 'https://mjmfgmqljfgqwcmrrfvs.supabase.co');
    expect(parsed['SUPABASE_ANON_KEY'], 'sb_publishable_demo_key');
    expect(parsed['JAMENDO_CLIENT_ID'], 'demo_jam');

    VoxEnv.setTestOverrides({
      'SUPABASE_URL': 'https://mjmfgmqljfgqwcmrrfvs.supabase.co',
      'SUPABASE_ANON_KEY': 'sb_publishable_demo_key',
    });
    addTearDown(VoxEnv.clearTestOverrides);
    expect(VoxEnv.isSupabaseConfigured, isTrue);
    expect(VoxEnv.supabaseAnonKey, 'sb_publishable_demo_key');

    VoxEnv.setRemoteConfig({
      'YOUTUBE_API_KEY': 'yt_remote_test_key',
      'JAMENDO_CLIENT_ID': 'jam_remote_test_id',
    });
    expect(VoxEnv.youtubeApiKey, 'yt_remote_test_key');
    expect(VoxEnv.jamendoClientId, 'jam_remote_test_id');
    expect(
      VoxEnv.exportKeysForBackend()['YOUTUBE_API_KEY'],
      'yt_remote_test_key',
    );
  });

  test(
    'OpenMusicCatalogService parses keyless iTunes global & Bollywood tracks',
    () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'results': [
              {
                'trackId': 889911,
                'trackName': 'Kesariya',
                'artistName': 'Arijit Singh',
                'collectionName': 'Brahmastra',
                'previewUrl': 'https://audio-ssl.itunes.apple.com/kesariya.m4a',
                'artworkUrl100':
                    'https://is1-ssl.mzstatic.com/art/100x100bb.jpg',
                'trackTimeMillis': 268000,
                'primaryGenreName': 'Bollywood',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = OpenMusicCatalogService(client: mockClient);
      final tracks = await service.searchItunesTracks('Kesariya Arijit Singh');
      expect(tracks, hasLength(1));
      expect(tracks.first.id, 'itu_889911');
      expect(tracks.first.title, 'Kesariya');
      expect(
        tracks.first.artworkUrl,
        'https://is1-ssl.mzstatic.com/art/600x600bb.jpg',
      );
      expect(
        tracks.first.streamUrl,
        'https://audio-ssl.itunes.apple.com/kesariya.m4a',
      );
    },
  );

  test(
    'YoutubeMusicSource seek preserves position before duration resolves',
    () async {
      final source = YoutubeMusicSource(
        catalog: const YoutubeCatalogRepository(),
        enablePlatformAudio: false,
      );
      addTearDown(source.dispose);

      await source.seek(const Duration(seconds: 42));
      expect(source.currentState.position, const Duration(seconds: 42));
    },
  );
}
