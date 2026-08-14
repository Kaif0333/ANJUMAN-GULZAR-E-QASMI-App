import 'package:anjuman_gulzar_e_qasmi/features/videos/data/youtube_link.dart';
import 'package:flutter_test/flutter_test.dart';

/// FR-191 puts the whole burden of link parsing on one write-time function:
/// the reader never parses a URL, so anything this misses becomes a tile that
/// opens nothing, in front of the community, with no way to tell from the
/// list that it is broken (ADR-0013 — YouTube serves a picture for a deleted
/// video rather than a 404).
void main() {
  // The example ID from docs/04-DATA-MODEL.md 7.4, so the fixture and the
  // data model stay recognisably the same shape.
  const id = 'Kt7bV2xQ9La';

  group('accepts what a committee member can actually paste', () {
    const accepted = <String, String>{
      'a bare ID': id,
      'a bare ID with spaces around it': '  $id  ',
      'the desktop watch URL': 'https://www.youtube.com/watch?v=$id',
      'no www': 'https://youtube.com/watch?v=$id',
      'the mobile host': 'https://m.youtube.com/watch?v=$id',
      'the music host': 'https://music.youtube.com/watch?v=$id',
      'http rather than https': 'http://www.youtube.com/watch?v=$id',
      'no scheme at all': 'www.youtube.com/watch?v=$id',
      'no scheme and no www': 'youtube.com/watch?v=$id',
      'the share-sheet short link': 'https://youtu.be/$id',
      'a short link with a start time': 'https://youtu.be/$id?t=90',
      'a short link with the share tag': 'https://youtu.be/$id?si=AbCdEf',
      'a short link with no scheme': 'youtu.be/$id',
      'a Short': 'https://www.youtube.com/shorts/$id',
      'an embed URL': 'https://www.youtube.com/embed/$id',
      'the no-cookie embed host': 'https://www.youtube-nocookie.com/embed/$id',
      'a past live stream': 'https://www.youtube.com/live/$id',
      'the legacy /v/ form': 'https://www.youtube.com/v/$id',
      'a video inside a playlist':
          'https://www.youtube.com/watch?v=$id&list=PLabc123&index=4',
      'the playlist parameter first':
          'https://www.youtube.com/watch?list=PLabc123&v=$id',
      'a URL with a fragment': 'https://www.youtube.com/watch?v=$id#t=1m',
      'an uppercase host': 'https://WWW.YouTube.com/watch?v=$id',
    };

    accepted.forEach((description, input) {
      test(description, () => expect(YouTubeLink.idFrom(input), id));
    });
  });

  group('refuses what must not become a tile', () {
    const refused = <String, String>{
      'empty': '',
      'whitespace': '   ',
      'plain words': 'majlis recording 1447',
      // The dangerous case: an eleven-character run on a host that is not
      // YouTube. Scanning any string for [A-Za-z0-9_-]{11} would accept this
      // and publish a link that opens nothing.
      'a non-YouTube host carrying an ID-shaped segment':
          'https://vimeo.com/$id',
      'a look-alike host': 'https://youtube.com.evil.example/watch?v=$id',
      'a channel URL, which is not a video':
          'https://www.youtube.com/@AnjumanGulzarEQasimi',
      'a YouTube URL with no video at all': 'https://www.youtube.com/',
      'a ten-character ID': 'https://www.youtube.com/watch?v=Kt7bV2xQ9L',
      'a twelve-character ID': 'https://www.youtube.com/watch?v=Kt7bV2xQ9Laa',
      'an ID with an illegal character':
          'https://www.youtube.com/watch?v=Kt7bV2xQ9L!',
    };

    refused.forEach((description, input) {
      test(description, () => expect(YouTubeLink.idFrom(input), isNull));
    });
  });

  test('isId recognises a stored value', () {
    expect(YouTubeLink.isId(id), isTrue);
    expect(YouTubeLink.isId('https://youtu.be/$id'), isFalse);
  });

  test('builds the canonical watch URL (FR-190)', () {
    expect(YouTubeLink.watchUrl(id), 'https://www.youtube.com/watch?v=$id');
  });

  // ADR-0018 §3: maxresdefault and sddefault 404 for a large share of videos;
  // hqdefault exists for every one. This assertion is the guard on that.
  test('builds the hqdefault thumbnail and nothing else', () {
    expect(YouTubeLink.thumbnailUrl(id), contains('hqdefault.jpg'));
    expect(YouTubeLink.thumbnailUrl(id), isNot(contains('maxresdefault')));
    expect(YouTubeLink.thumbnailUrl(id), isNot(contains('sddefault')));
  });

  test('an ID survives a round trip through the watch URL', () {
    expect(YouTubeLink.idFrom(YouTubeLink.watchUrl(id)), id);
  });
}
