import 'bootstrap.dart';
import 'core/env/flavor.dart';

/// Production entrypoint — points at the `anjuman-prod` Firebase project.
///
///   flutter build appbundle --release --flavor prod -t lib/main_prod.dart \
///     --dart-define-from-file=config/prod.json \
///     --obfuscate --split-debug-info=build/symbols/$VERSION
void main() => bootstrap(Flavor.prod);
