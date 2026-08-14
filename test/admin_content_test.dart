import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_models.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_search_tokens.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_text.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_time.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/localized_draft.dart';
import 'package:flutter_test/flutter_test.dart';

/// The admin content CMS writes directly against `firestore.rules`, and a
/// write that disagrees with the contract fails as a bare `permission-denied`
/// naming no field. These tests pin the four pieces of logic that decide
/// whether a write is well formed at all: text hygiene, the search tokeniser,
/// venue time, and the localised-map shape.
void main() {
  group('AdminText', () {
    test('AC-FRM-2: every accepted phone form normalises to one E.164', () {
      // The exact four cases in 02-SPECIFICATION.md AC-FRM-2, including the
      // Urdu-keyboard digits that a committee member will actually type.
      for (final input in [
        '+91 98765 43210',
        '098765 43210',
        '9876543210',
        '۹۸۷۶۵۴۳۲۱۰',
      ]) {
        expect(
          AdminText.toE164(input),
          '+919876543210',
          reason: 'failed for "$input"',
        );
      }
    });

    test('refuses a number that cannot be E.164', () {
      expect(AdminText.toE164('12345'), isNull);
      expect(AdminText.toE164('5876543210'), isNull); // Indian mobiles are 6-9
      expect(AdminText.toE164('not a number'), isNull);
    });

    test('an international number is kept as given', () {
      expect(AdminText.toE164('+44 20 7946 0018'), '+442079460018');
    });

    test('bidi controls are never persisted', () {
      // Built with fromCharCode: an invisible character in a source literal
      // is an editing hazard and a lint error (the rule in core/l10n/bidi).
      final lri = String.fromCharCode(0x2066);
      final pdi = String.fromCharCode(0x2069);
      final rlm = String.fromCharCode(0x200F);
      expect(AdminText.line('${lri}Chowk$pdi ${rlm}bazar'), 'Chowk bazar');
    });

    test('Arabic-Indic and Persian digits become ASCII', () {
      expect(AdminText.toAsciiDigits('۱۴۴۸'), '1448');
      expect(AdminText.toAsciiDigits('١٤٤٨'), '1448');
    });

    test('a block keeps paragraphs but collapses blank runs', () {
      expect(AdminText.block('one\n\n\n\n two  three'), 'one\n\ntwo three');
    });
  });

  group('AdminSearchTokens', () {
    test('a Roman query and an Urdu title reach the same key set', () {
      final tokens = AdminSearchTokens.build([
        ['Majlis-e-Shab-e-Ashur', 'مجلسِ شبِ عاشور'],
      ]);
      // The 1-character "e" is dropped by the length >= 2 rule (FR-390).
      expect(tokens, contains('majlis'));
      expect(tokens, contains('shab'));
      expect(tokens, contains('ashur'));
      expect(tokens, isNot(contains('e')));
    });

    test('the Roman folds collapse the spellings of one name', () {
      expect(AdminSearchTokens.tokensOf('Qasmi'), ['kasmi']);
      expect(AdminSearchTokens.tokensOf('Kaasmi'), ['kasmi']);
      expect(AdminSearchTokens.tokensOf('Hussain'), ['husain']);
      expect(AdminSearchTokens.tokensOf('Wilayat'), ['vilayat']);
      expect(AdminSearchTokens.tokensOf('Hussāin'), ['husain']);
    });

    test('the Urdu folds normalise the variants a typist mixes', () {
      // Arabic yeh/kaf and a heh variant fold to their Urdu forms, so the
      // same word typed on two keyboards produces one token.
      expect(
        AdminSearchTokens.tokensOf('كربلاي'),
        AdminSearchTokens.tokensOf('کربلای'),
      );
      expect(
        AdminSearchTokens.tokensOf('عاشوره'),
        AdminSearchTokens.tokensOf('عاشورہ'),
      );
    });

    test('tashkeel never reaches a token', () {
      expect(
        AdminSearchTokens.tokensOf('مَجْلِس'),
        AdminSearchTokens.tokensOf('مجلس'),
      );
    });

    test('the array is capped at 120, earlier fields first', () {
      final many = List.generate(200, (i) => 'word$i').join(' ');
      final tokens = AdminSearchTokens.build([
        ['title'],
        [many],
      ]);
      expect(tokens.length, AdminSearchTokens.cap);
      expect(tokens, contains('title'));
    });
  });

  group('AdminTime', () {
    test('the community day starts at 04:00, not midnight', () {
      // A 20:00 majlis is filed under its own date …
      expect(AdminTime.communityDayKey(DateTime(2026, 9, 8, 20)), '2026-09-08');
      // … and an all-night programme that runs to 02:00 belongs to the
      // evening it began, not the morning it ended (04 section 6.2).
      expect(AdminTime.communityDayKey(DateTime(2026, 9, 9, 2)), '2026-09-08');
      expect(AdminTime.communityDayKey(DateTime(2026, 9, 9, 4)), '2026-09-09');
    });

    test('a wall clock survives the round trip through UTC', () {
      final wall = DateTime(2026, 9, 8, 23, 30);
      expect(AdminTime.toWallClock(AdminTime.toInstant(wall)), wall);
    });

    test('a 20:00 IST majlis stores the right UTC instant (AC-ADE-1)', () {
      final instant = AdminTime.toInstant(DateTime(2026, 9, 8, 20));
      expect(instant.isUtc, isTrue);
      expect(instant, DateTime.utc(2026, 9, 8, 14, 30));
    });

    test('crossesMidnight follows the civil date, not the clock', () {
      expect(
        AdminTime.crossesMidnight(
          DateTime(2026, 9, 8, 23),
          DateTime(2026, 9, 9, 4),
        ),
        isTrue,
      );
      expect(
        AdminTime.crossesMidnight(
          DateTime(2026, 9, 8, 20),
          DateTime(2026, 9, 8, 23),
        ),
        isFalse,
      );
    });
  });

  group('LocalizedDraft', () {
    test('an empty locale is omitted, never written as an empty string', () {
      final draft = LocalizedDraft(en: 'Majlis', ur: '   ');
      expect(draft.toMap(), {'en': 'Majlis'});
      expect(draft.missing, {AdminLocale.ur, AdminLocale.urLatn});
    });

    test('the fallback chain of 04 section 2 is honoured', () {
      final onlyEnglish = LocalizedDraft(en: 'Majlis');
      expect(onlyEnglish.resolve(AdminLocale.ur), 'Majlis');
      final urduAndRoman = LocalizedDraft(ur: 'مجلس', urLatn: 'Majlis');
      // English falls back to Roman before Nastaliq: a Latin reader can read
      // Roman Urdu, but not the Arabic script.
      expect(urduAndRoman.resolve(AdminLocale.en), 'Majlis');
    });

    test('an entirely empty map resolves to null', () {
      expect(LocalizedDraft().resolve(AdminLocale.en), isNull);
    });
  });

  group('draft validation', () {
    MajlisDraft majlis({
      LocalizedDraft? title,
      DateTime? start,
      DateTime? end,
    }) => MajlisDraft(
      title: title ?? LocalizedDraft(en: 'Majlis-e-Shab-e-Ashur'),
      venueName: LocalizedDraft(en: 'Imambargah Gulzar E Qasimi'),
      startWall: start ?? DateTime(2026, 9, 8, 20),
      endWall: end ?? DateTime(2026, 9, 8, 23),
      hijriYear: 1448,
      hijriMonth: 1,
      hijriDay: 10,
    );

    test('a complete majlis passes', () {
      expect(majlis().validate(), isEmpty);
    });

    test('FR-272: saving with English empty is blocked', () {
      final problems = majlis(title: LocalizedDraft(ur: 'مجلس')).validate();
      expect(problems, contains(DraftProblem.englishMissing));
    });

    test('the end must be after the start', () {
      final problems = majlis(
        start: DateTime(2026, 9, 8, 22),
        end: DateTime(2026, 9, 8, 21),
      ).validate();
      expect(problems, contains(DraftProblem.endNotAfterStart));
    });

    test('a majlis may not run longer than 18 hours', () {
      final problems = majlis(
        start: DateTime(2026, 9, 8, 20),
        end: DateTime(2026, 9, 9, 20),
      ).validate();
      expect(problems, contains(DraftProblem.spanTooLong));
    });

    test('an announcement needs a body as well as a title', () {
      final problems = AnnouncementDraft(
        title: LocalizedDraft(en: 'Juloos route change'),
      ).validate();
      expect(problems, contains(DraftProblem.allLocalesEmpty));
    });

    test('priority stays inside 0 to 2', () {
      final draft = AnnouncementDraft(
        title: LocalizedDraft(en: 'Notice'),
        body: LocalizedDraft(en: 'Body'),
        priority: 3,
      );
      expect(draft.validate(), contains(DraftProblem.priorityOutOfRange));
    });

    test('a committee number is normalised, not merely accepted', () {
      final draft = CommitteeDraft(
        name: LocalizedDraft(en: 'Sayyid Mohammad Qasim'),
        designation: LocalizedDraft(en: 'Sadr'),
        phoneInput: '098765 43210',
      );
      expect(draft.validate(), isEmpty);
      expect(draft.phoneE164, '+919876543210');
    });

    test('a malformed committee number is refused', () {
      final draft = CommitteeDraft(
        name: LocalizedDraft(en: 'Sayyid Mohammad Qasim'),
        designation: LocalizedDraft(en: 'Sadr'),
        phoneInput: '12345',
      );
      expect(draft.validate(), contains(DraftProblem.phoneInvalid));
    });
  });
}
