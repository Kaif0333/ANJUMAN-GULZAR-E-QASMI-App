import 'package:anjuman_gulzar_e_qasmi/features/admin/data/localized_draft.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/data/gallery_models.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/data/gallery_photo_pipeline.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/data/gallery_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/presentation/gallery_photo.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

/// The gallery, without Firebase.
///
/// These pin the four things that decide whether a photograph can reach a
/// member at all, each of which fails silently rather than loudly if it
/// drifts:
///  * the Storage object name, which `storage.rules` matches against
///    `^[A-Za-z0-9._-]{1,128}$` and refuses with a bare 403 otherwise;
///  * FR-180, the hidden-if-empty rule — an album published before its
///    photographs are uploaded is an empty room behind a door;
///  * the album title contract from `04 §7.4`, which the rules enforce as
///    `i18n(title, 120)`;
///  * the count strings, in **all three locales**, because `ur_Latn` is
///    generated as a SUBCLASS of `ur` and a key missing from it renders in
///    the Arabic script to a reader who may not read that script at all.
void main() {
  group('Storage object names', () {
    /// The `safeName()` predicate copied verbatim from the deployed
    /// `storage.rules`. If this test and that file ever disagree, uploads
    /// fail as `unauthorized` with nothing in the message naming why.
    final safeName = RegExp(r'^[A-Za-z0-9._-]{1,128}$');

    test('a Firestore auto-ID yields a name storage.rules accepts', () {
      // Twenty characters of [A-Za-z0-9], the documented auto-ID shape.
      const id = 'Gz7Kq2aB9cD0eF1gH2iJ';
      expect(safeName.hasMatch(GalleryPhotoPipeline.objectName(id)), isTrue);
      expect(
        safeName.hasMatch(GalleryPhotoPipeline.thumbObjectName(id)),
        isTrue,
      );
    });

    test('the full image and its thumbnail never collide', () {
      const id = 'Gz7Kq2aB9cD0eF1gH2iJ';
      expect(
        GalleryPhotoPipeline.objectName(id),
        isNot(GalleryPhotoPipeline.thumbObjectName(id)),
      );
    });

    test('the picker file name is never what reaches Storage', () {
      // A real camera roll: spaces, brackets, Urdu, a colon. Every one of
      // these fails safeName(), which is why the item id is used instead.
      for (final picked in [
        'IMG 2026-08-14 (1).jpg',
        'تصویر ۱.jpg',
        'Screenshot: majlis.png',
      ]) {
        expect(safeName.hasMatch(picked), isFalse, reason: picked);
      }
    });
  });

  group('FR-277 / 04 §7.4 budgets', () {
    test('the compression budget is the one the specification names', () {
      expect(GalleryPhotoPipeline.maxLongEdge, 1920);
      expect(GalleryPhotoPipeline.jpegQuality, 82);
      expect(GalleryPhotoPipeline.maxBytes, 2 * 1024 * 1024);
    });

    test('the thumbnail is the 480 px derivative the data model requires', () {
      expect(GalleryPhotoPipeline.thumbLongEdge, 480);
    });

    test(
      'everything uploaded declares a content type storage.rules allows',
      () {
        expect(
          RegExp(
            r'^image/(jpeg|png|webp)$',
          ).hasMatch(GalleryPhotoPipeline.contentType),
          isTrue,
        );
      },
    );
  });

  group('GalleryAlbum', () {
    GalleryAlbum album({
      String? en,
      String? ur,
      int itemCount = 0,
      int? photoCount,
      GalleryStatus status = GalleryStatus.draft,
    }) => GalleryAlbum(
      id: 'Gz7Kq2',
      title: LocalizedDraft(en: en, ur: ur),
      itemCount: itemCount,
      photoCount: photoCount ?? itemCount,
      status: status,
    );

    test('FR-272: English is required', () {
      expect(
        album(ur: 'عاشورہ جلوس').validate(),
        contains(GalleryProblem.englishMissing),
      );
      expect(album(en: 'Ashura Juloos').validate(), isEmpty);
    });

    test('a title empty in every locale is refused', () {
      expect(album().validate(), contains(GalleryProblem.allLocalesEmpty));
    });

    test('the 120-character cap from 04 §7.4 is enforced in the editor', () {
      expect(album(en: 'a' * 120).validate(), isEmpty);
      expect(album(en: 'a' * 121).validate(), contains(GalleryProblem.tooLong));
    });

    test('FR-180: a published album with no photographs stays hidden', () {
      expect(
        album(
          en: 'Ashura Juloos',
          status: GalleryStatus.published,
        ).visibleToMembers,
        isFalse,
      );
      expect(
        album(
          en: 'Ashura Juloos',
          status: GalleryStatus.published,
          itemCount: 1,
        ).visibleToMembers,
        isTrue,
      );
    });

    test('a draft is never visible, however many photographs it holds', () {
      expect(album(en: 'Ashura Juloos', itemCount: 42).visibleToMembers, false);
    });

    test(
      'a VIDEO-ONLY album is hidden from members even though it has an item',
      () {
        // Every published YouTube link creates its own album carrying one
        // `youtube` item. Filtering visibility on itemCount drew a Gallery
        // card for each of them that opened to "no photographs yet" — a dead
        // end that fires the moment the committee publishes its first video.
        expect(
          album(
            en: 'Majlis recording',
            itemCount: 1,
            photoCount: 0,
            status: GalleryStatus.published,
          ).visibleToMembers,
          false,
        );
      },
    );
  });

  group('GalleryItemKind', () {
    test('the four keys are the ones firestore.rules accepts', () {
      expect(GalleryItemKind.fromKey('photo'), GalleryItemKind.photo);
      expect(GalleryItemKind.fromKey('youtube'), GalleryItemKind.youtube);
      expect(GalleryItemKind.fromKey('link'), GalleryItemKind.link);
      // ADR-0021 D4.
      expect(GalleryItemKind.fromKey('document'), GalleryItemKind.document);
    });

    test('an unknown type is null rather than silently a photograph', () {
      // A tile that claims to be a photograph and is not would paint the
      // broken glyph with no way to recover.
      expect(GalleryItemKind.fromKey('video'), isNull);
      expect(GalleryItemKind.fromKey(null), isNull);
    });
  });

  group('count strings resolve in all three locales', () {
    // The three forms are selected in Dart rather than by an ICU plural (see
    // galleryPhotoCountLabel), so this is what proves every locale actually
    // carries all three and none of them silently falls back to the Urdu
    // Arabic script for a Roman Urdu reader.
    for (final locale in const [
      Locale('en'),
      Locale('ur'),
      Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
    ]) {
      test('$locale', () async {
        final l10n = await AppLocalizations.delegate.load(locale);
        final rendered = <String>{};
        for (final count in [0, 1, 2, 42]) {
          final label = galleryPhotoCountLabel(l10n, count);
          expect(label, isNotEmpty);
          rendered.add(label);
          expect(l10n.adminRecounted(label), contains(label));
        }
        // Zero, one and many are three distinct sentences, not one repeated.
        expect(rendered.length, 4);
        expect(l10n.galleryPhotoPosition(3, 24), isNotEmpty);
        expect(l10n.adminUploadProgress(3, 24), isNotEmpty);
      });
    }

    test('the number appears only in the many form', () async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(galleryPhotoCountLabel(l10n, 42), contains('42'));
      expect(galleryPhotoCountLabel(l10n, 1), isNot(contains('42')));
      // A negative count can only come from a drifted counter; it must read
      // as none rather than as "-1 photographs".
      expect(galleryPhotoCountLabel(l10n, -1), galleryPhotoCountLabel(l10n, 0));
    });
  });

  group('documents (ADR-0021 D4)', () {
    final safeName = RegExp(r'^[A-Za-z0-9._-]{1,128}$');

    test('the PDF object name is one storage.rules accepts', () {
      const id = 'Gz7Kq2aB9cD0eF1gH2iJ';
      final name = GalleryRepository.documentObjectName(id);
      expect(safeName.hasMatch(name), isTrue);
      expect(name, endsWith('.pdf'));
      // Never collides with the photograph derivatives of the same id.
      expect(name, isNot(GalleryPhotoPipeline.objectName(id)));
    });

    test('the content type and cap mirror storage.rules isDocument()', () {
      expect(GalleryRepository.documentContentType, 'application/pdf');
      expect(GalleryRepository.documentMaxBytes, 20 * 1024 * 1024);
    });

    test('a document name is capped where the rules cap it', () {
      expect(GalleryItem.nameMaxChars, 160);
    });

    test('an album counts its documents as files beside its photographs', () {
      // documentCount is explicit (ADR-0021 D4): `itemCount - photoCount`
      // would have counted a video link as a file.
      final album = GalleryAlbum(
        id: 'a1',
        title: LocalizedDraft(en: 'Programme'),
        itemCount: 6,
        photoCount: 3,
        documentCount: 2,
        status: GalleryStatus.published,
      );
      expect(album.otherCount, 2);
      // An album written before documentCount existed reads as zero files.
      expect(GalleryAlbum(id: 'a2', itemCount: 1, photoCount: 0).otherCount, 0);
    });

    test('a document-only album IS visible; a video-only one is not', () {
      // A programme PDF alone makes an album worth opening (ADR-0021 D4).
      expect(
        GalleryAlbum(
          id: 'a1',
          title: LocalizedDraft(en: 'Notices'),
          itemCount: 2,
          photoCount: 0,
          documentCount: 2,
          status: GalleryStatus.published,
        ).visibleToMembers,
        isTrue,
      );
      // One album per published YouTube link: neither count moves, so it
      // stays on the Videos screen and off the Gallery (FR-180).
      expect(
        GalleryAlbum(
          id: 'v1',
          title: LocalizedDraft(en: 'Noha'),
          itemCount: 1,
          photoCount: 0,
          status: GalleryStatus.published,
        ).visibleToMembers,
        isFalse,
      );
    });

    test('a document item knows what it is', () {
      final doc = GalleryItem(
        id: 'd1',
        kind: GalleryItemKind.document,
        url: 'https://example.invalid/d1.pdf',
        thumbUrl: '',
        caption: LocalizedDraft(),
        sortOrder: 1,
        name: 'Majlis programme',
      );
      expect(doc.isDocument, isTrue);
      expect(doc.copyWith(name: 'Renamed').name, 'Renamed');
    });
  });

  group('album labels', () {
    for (final locale in const [
      Locale('en'),
      Locale('ur'),
      Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
    ]) {
      test(
        '$locale: the date keeps Latin digits and an abbreviated month',
        () async {
          final l10n = await AppLocalizations.delegate.load(locale);
          final label = galleryAlbumDate(l10n, DateTime(2024, 6, 12));
          expect(label, contains('12'));
          expect(label, contains('2024'));
          expect(label, contains(l10n.galleryMonthShort6));
          // Never Eastern Arabic-Indic digits (06 §9.4 rule 5).
          expect(label, isNot(contains('۱')));
        },
      );
    }

    test('the count line adds files only when there are any', () async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      // documentCount is explicit (ADR-0021 D4); `items - photos` would
      // count a video link as a file.
      GalleryAlbum album(int items, int photos) => GalleryAlbum(
        id: 'a',
        itemCount: items,
        photoCount: photos,
        documentCount: items - photos,
        status: GalleryStatus.published,
      );
      expect(
        galleryAlbumCountLabel(l10n, album(3, 3)),
        galleryPhotoCountLabel(l10n, 3),
      );
      expect(
        galleryAlbumCountLabel(l10n, album(4, 3)),
        contains(l10n.galleryFileCountOne),
      );
      expect(
        galleryAlbumCountLabel(l10n, album(5, 3)),
        contains(l10n.galleryFileCountMany(2)),
      );
    });
  });
}
