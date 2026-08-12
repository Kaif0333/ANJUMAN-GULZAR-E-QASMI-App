import 'dart:io' show Platform;
import 'dart:ui' show FrameTiming;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../ui/ui.dart';

/// Device performance tier — docs/07-MOTION-3D-SPEC.md §7.
///
/// Every effect fallback is a Widget chosen by tier at build time, never a
/// runtime `if` inside paint().
enum DeviceTier {
  /// Android sdk >= 31, cores >= 8, RAM >= 6 GB; iOS >= 4 GB on 15+.
  a,

  /// Android sdk >= 26, RAM >= 3 GB; all other iOS.
  b,

  /// The rest — or demoted by the watchdog. Shaders off, static fallbacks.
  c;

  DeviceTier demoted() => switch (this) {
    a => b,
    b || c => c,
  };

  /// Floor comparison: [c] is the lowest.
  bool atMost(DeviceTier floor) => index >= floor.index;
}

/// Classified once at startup, cached for the session, persisted only on
/// demotion — docs/07 §7. The jank watchdog demotes and NEVER promotes: it is
/// a stability control, not a benchmark.
final class Perf {
  Perf._(this._prefs, DeviceTier initial) : tier = ValueNotifier(initial);

  static const _floorKey = 'perf.tierFloor';

  final SharedPreferences _prefs;

  /// The live tier. Widgets rebuild through [PerfScope]; the notifier exists
  /// so a mid-session demotion propagates without a restart.
  final ValueNotifier<DeviceTier> tier;

  // Rolling 120-frame window; > 25 % of frames over 32 ms, twice in one
  // session, demotes one tier permanently. (A "8 of 120" trigger would be
  // 6.7 % and would demote on one unlucky scroll — docs/07 §7.)
  static const _window = 120;
  static const _badFrame = Duration(milliseconds: 32);
  final List<bool> _frames = [];
  int _strikes = 0;
  bool _demotedThisSession = false;

  static Future<Perf> init() async {
    final prefs = await SharedPreferences.getInstance();
    var tier = await _classify();

    // A persisted demotion is a measurement of THIS device's real behaviour;
    // it outranks the static classification forever.
    final floorName = prefs.getString(_floorKey);
    if (floorName != null) {
      final floor = DeviceTier.values.asNameMap()[floorName];
      if (floor != null && !tier.atMost(floor)) tier = floor;
    }

    final perf = Perf._(prefs, tier);
    WidgetsBinding.instance.addTimingsCallback(perf._onTimings);
    return perf;
  }

  static Future<DeviceTier> _classify() async {
    try {
      final plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final info = await plugin.androidInfo;
        final sdk = info.version.sdkInt;
        final ramMb = info.physicalRamSize; // MB
        final cores = Platform.numberOfProcessors;
        if (sdk >= 31 && cores >= 8 && ramMb >= 6144) return DeviceTier.a;
        if (sdk >= 26 && ramMb >= 3072) return DeviceTier.b;
        return DeviceTier.c;
      }
      if (Platform.isIOS) {
        final info = await plugin.iosInfo;
        final ramMb = info.physicalRamSize;
        return ramMb >= 4096 ? DeviceTier.a : DeviceTier.b;
      }
    } catch (_) {
      // Classification must never crash startup; tier B is the safe middle.
    }
    return DeviceTier.b;
  }

  void _onTimings(List<FrameTiming> timings) {
    if (_demotedThisSession || tier.value == DeviceTier.c) return;
    for (final t in timings) {
      _frames.add(t.totalSpan > _badFrame);
      if (_frames.length < _window) continue;
      final bad = _frames.where((b) => b).length;
      _frames.clear();
      if (bad * 4 > _window) {
        // > 25 %
        _strikes++;
        if (_strikes >= 2) {
          _demote();
          return;
        }
      }
    }
  }

  void _demote() {
    _demotedThisSession = true; // one demotion per session, never a cascade
    final next = tier.value.demoted();
    tier.value = next;
    // Fire-and-forget: losing the write costs one re-measurement next launch.
    _prefs.setString(_floorKey, next.name);
  }
}

/// Inherited access — `PerfScope.of(context)` rebuilds dependents when the
/// watchdog demotes mid-session.
class PerfScope extends InheritedNotifier<ValueNotifier<DeviceTier>> {
  PerfScope({super.key, required Perf perf, required super.child})
    : super(notifier: perf.tier);

  static DeviceTier of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PerfScope>();
    assert(scope != null, 'PerfScope is missing above this context');
    return scope!.notifier!.value;
  }
}
