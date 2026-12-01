# Music Rights & Audio Provenance

VoxBuds **never** uses or implies Spotify content, YouTube scraping, or unlicensed audio streams. Every track playable in VoxBuds has an explicitly verified license documented below.

## Reference Repository Audit
- **BitChord (`https://github.com/kushagrasinghx/BitChord.git`)**: Audited in Phase 0 and **rejected** as a `MusicSource` because it is licensed under GPLv3 and relies on unofficial YouTube Music (InnerTube), JioSaavn, and Spotify integrations that do not provide clear commercial/Google Play distribution rights.

## Verified CC0 Bundled Stems (`assets/audio/`)
Original synthesized harmonic pad + pulse stems generated specifically for VoxBuds and released under **CC0 1.0 Universal (Public Domain Dedication)**. Zero third-party samples or copyrighted recordings are included.

| Asset Path | Mapped Genres / Track IDs | BPM Feel | License | Notes |
| --- | --- | --- | --- | --- |
| `assets/audio/stem_synth.wav` | Synth-pop (`s1`, `s2`, `s3`, `s31`) | 118 BPM | CC0 1.0 | Original seamless 6s synthesized stem (16 kHz PCM WAV) |
| `assets/audio/stem_rnb.wav` | R&B / Jazz soul (`s4`–`s6`, `s29`, `s30`) | 92 BPM | CC0 1.0 | Original seamless 6s synthesized stem (16 kHz PCM WAV) |
| `assets/audio/stem_indie.wav` | Indie rock / Alternative (`s7`–`s9`, `s27`, `s28`) | 132 BPM | CC0 1.0 | Original seamless 6s synthesized stem (16 kHz PCM WAV) |
| `assets/audio/stem_latin.wav` | Latin pop / Hip-hop (`s10`–`s15`, `s32`) | 100 BPM | CC0 1.0 | Original seamless 6s synthesized stem (16 kHz PCM WAV) |
| `assets/audio/stem_lofi.wav` | Ambient / Lo-fi / Folk (`s18`–`s24`, `s33`, `s34`) | 78 BPM | CC0 1.0 | Original seamless 6s synthesized stem (16 kHz PCM WAV) |
| `assets/audio/stem_electronic.wav` | Electronic / Dance (`s16`, `s17`, `s25`, `s26`) | 126 BPM | CC0 1.0 | Original seamless 6s synthesized stem (16 kHz PCM WAV) |

## Remote Extension Path (`MusicSource` Interface)
- `lib/features/player/domain/music_source.dart` defines an interchangeable `MusicSource` contract (`CatalogMusicSource` backed by `just_audio` + `audio_service`).
- Remote streaming in future releases should integrate only licensed APIs (e.g., Audius CC/royalty-free endpoints or Jamendo Commercial API) with explicit attribution metadata per track.
