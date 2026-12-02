/// Vox Motion engine for VoxBuds.
///
/// Tier 1 & Tier 2 primitives: Drop-to-Send metaballs, Mood-Morph, Context
/// Portal, Presence Drift, Equalizer typing, Echo-ripple ticks, Calm Switch,
/// Mood Compass, Session Arc, Singing Wave, `BeatClock`, and `FrameBudgetMonitor`.
library;

export 'src/aurora_backdrop.dart';
export 'src/beat_clock.dart';
export 'src/calm_switch.dart';
export 'src/context_portal.dart';
export 'src/drop_bus.dart';
export 'src/drop_layer.dart';
export 'src/eq_typing.dart';
export 'src/frame_budget_monitor.dart';
export 'src/mood_compass.dart';
export 'src/mood_morph.dart';
export 'src/motion_level.dart';
export 'src/presence_orb.dart';
export 'src/press_squish.dart';
export 'src/prism_glass.dart';
export 'src/ring_burst.dart';
export 'src/session_arc.dart';
export 'src/singing_wave.dart';
export 'src/test_env_stub.dart' if (dart.library.io) 'src/test_env_io.dart';
export 'src/tokens.dart';
export 'src/vox_glass.dart';
