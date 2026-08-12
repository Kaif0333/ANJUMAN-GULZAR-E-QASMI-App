import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The single SharedPreferences instance, loaded once in [bootstrap] and
/// injected here. The placeholder throws so a forgotten override is a loud
/// first-frame crash in development, never a silent null in production.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in bootstrap()',
  ),
);
