import 'bootstrap.dart';
import 'core/env/flavor.dart';

/// Development entrypoint — points at the `anjuman-dev` Firebase project.
///
///   flutter run --flavor dev -t lib/main_dev.dart \
///     --dart-define-from-file=config/dev.json
void main() => bootstrap(Flavor.dev);
