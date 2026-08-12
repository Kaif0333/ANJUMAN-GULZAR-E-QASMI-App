import 'dart:ui' show FragmentProgram, FragmentShader;

import 'package:flutter/foundation.dart';

/// Loads every FragmentProgram once and holds one FragmentShader instance per
/// program for the app's lifetime — docs/07-MOTION-3D-SPEC.md §8.4.
///
/// Impeller precompiles only its BUILT-IN shaders; ours compile on first use,
/// and a first-use compile on a scrolling screen is a visible jank spike
/// (AC-SPL-4: shaders compile at splash, never later). `--cache-sksl` is dead.
///
/// Callers treat the getters as nullable: null means "not compiled yet or
/// failed", and every call site already has a tier-C fallback widget, so a
/// missing shader degrades to the same path as a budget device — never a
/// crash, never a wait.
abstract final class ShaderCache {
  static FragmentShader? _alamSheen;
  static FragmentShader? _grainVignette;
  static FragmentShader? _emberBloom;

  static FragmentShader? get alamSheen => _alamSheen;
  static FragmentShader? get grainVignette => _grainVignette;
  static FragmentShader? get emberBloom => _emberBloom;

  static bool _started = false;

  /// Kicked off (unawaited) from bootstrap so compilation overlaps the splash
  /// animation. Idempotent; a second call is a no-op.
  static Future<void> ensureLoaded() async {
    if (_started) return;
    _started = true;
    Future<FragmentShader?> load(String asset) async {
      try {
        final program = await FragmentProgram.fromAsset(asset);
        return program.fragmentShader();
      } catch (error, stack) {
        // A missing/broken shader must never take the app down — the tier-C
        // fallback renders instead. Logged so it cannot fail silently.
        debugPrint('Shader $asset failed to load: $error\n$stack');
        return null;
      }
    }

    _alamSheen = await load('assets/shaders/alam_sheen.frag');
    _grainVignette = await load('assets/shaders/grain_vignette.frag');
    _emberBloom = await load('assets/shaders/ember_bloom.frag');
  }
}
