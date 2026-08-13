import 'package:flutter_riverpod/flutter_riverpod.dart';

/// FR-161's optimistic favourites, session-scoped: the real store is
/// `users/{uid}/favorites/{nohaId}` once the backend lands; this Notifier is
/// the drop-in stand-in so the heart, the Saved filter and the toggle
/// behaviour are already true to the spec.
class SavedNohas extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void toggle(String id) {
    state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};
  }
}

/// Session favourites keyed by noha id.
final savedNohasProvider = NotifierProvider<SavedNohas, Set<String>>(
  SavedNohas.new,
);
