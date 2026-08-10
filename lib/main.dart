import 'bootstrap.dart';
import 'core/env/flavor.dart';

/// Convenience entrypoint so a bare `flutter run` works during development.
/// It resolves to the **dev** flavor.
///
/// Release builds must always name the entrypoint and the flavor explicitly:
///   flutter build appbundle --flavor prod -t lib/main_prod.dart
void main() => bootstrap(Flavor.dev);
