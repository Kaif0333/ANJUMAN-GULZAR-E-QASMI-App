import 'package:anjuman_gulzar_e_qasmi/features/nohas/data/noha_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled collection loads', () async {
    final nohas = await loadNohas();
    expect(nohas.length, 20);
    expect(nohas.first.lyricsRoman, isNotNull);
    expect(nohas.first.lyricsUrdu, isNotNull);
  });
}
