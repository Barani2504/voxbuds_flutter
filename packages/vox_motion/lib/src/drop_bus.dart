import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reaction fired on the Vox Orb when a Drop-to-Send begins or lands.
enum OrbDropReaction {
  /// The Orb squeezes out a droplet toward a destination.
  squeeze,

  /// The Orb absorbs a droplet pulled into it.
  gulp,
}

/// Request to animate a flat crew-color droplet between two widget anchors.
@immutable
class DropRequest {
  /// Creates a [DropRequest].
  const new({
    required this.fromKey,
    required this.toKey,
    required this.color,
    this.onLand,
    this.fromOrb = false,
    this.toOrb = false,
  });

  /// Key of the originating widget.
  final GlobalKey fromKey;

  /// Key of the receiving widget.
  final GlobalKey toKey;

  /// Flat crew color of the droplet.
  final Color color;

  /// Invoked when the droplet lands (or immediately in Still mode).
  final VoidCallback? onLand;

  /// Whether the source is the Vox Orb (triggers [OrbDropReaction.squeeze]).
  final bool fromOrb;

  /// Whether the destination is the Vox Orb (triggers [OrbDropReaction.gulp]).
  final bool toOrb;
}

/// Coordinates Drop-to-Send anchors and events across the widget tree.
class DropBus extends ChangeNotifier {
  /// Anchor key attached to the floating Vox Orb core.
  final GlobalKey orbKey = GlobalKey(debugLabel: 'voxOrbAnchor');

  final List<ValueChanged<DropRequest>> _dropListeners =
      <ValueChanged<DropRequest>>[];
  final List<ValueChanged<OrbDropReaction>> _orbListeners =
      <ValueChanged<OrbDropReaction>>[];

  /// Registers a listener for [DropRequest] events and returns an unsubscribe callback.
  VoidCallback onDrop(ValueChanged<DropRequest> listener) {
    _dropListeners.add(listener);
    return () => _dropListeners.remove(listener);
  }

  /// Registers a listener for [OrbDropReaction] events and returns an unsubscribe callback.
  VoidCallback onOrbReaction(ValueChanged<OrbDropReaction> listener) {
    _orbListeners.add(listener);
    return () => _orbListeners.remove(listener);
  }

  /// Dispatches a [DropRequest] to the active `DropLayer`, or calls `onLand` directly if none is mounted.
  void launch(DropRequest request) {
    if (_dropListeners.isEmpty) {
      request.onLand?.call();
      return;
    }
    for (final listener in List<ValueChanged<DropRequest>>.of(_dropListeners)) {
      listener(request);
    }
  }

  /// Emits an [OrbDropReaction] to the Vox Orb.
  void emitOrb(OrbDropReaction reaction) {
    for (final listener in List<ValueChanged<OrbDropReaction>>.of(
      _orbListeners,
    )) {
      listener(reaction);
    }
  }
}

/// Shared [DropBus] provider connecting the Vox Orb, song cards, and chat composers.
final dropBusProvider = Provider<DropBus>((ref) {
  final bus = DropBus();
  ref.onDispose(bus.dispose);
  return bus;
});
