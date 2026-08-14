import '../../../l10n/generated/app_localizations.dart';

/// The five DPDP purposes — docs/12-PRIVACY-COMPLIANCE.md §4, docs/02 §4.1.
///
/// The `id` and the notice text live in the SAME object on purpose. The server
/// hashes the notice string we send and stores it as `noticeVersionHash`, which
/// is the evidence of *what this member actually read*. If the id and the copy
/// could drift apart in two files, that evidence quietly becomes a lie.
///
/// Ids are exactly the five the `setConsent` callable accepts
/// (`functions/src/consent.ts`); anything else is rejected `unknown_purpose`.
enum ConsentPurpose {
  /// Blocking. Withdrawal is account deletion, and the callable refuses it
  /// with `use_delete_account` rather than pretending a toggle did something.
  membershipRecord(id: 'membership_record', withdrawable: false),

  /// Blocking (docs/12 §4, §9). The server would accept a withdrawal, but an
  /// account whose holder has un-declared being an adult may not exist — so
  /// the UI routes it to deletion exactly like [membershipRecord].
  ageDeclaration(id: 'age_declaration', withdrawable: false),

  pushNotifications(id: 'push_notifications', withdrawable: true),
  galleryAppearance(id: 'gallery_appearance', withdrawable: true),
  directoryListing(id: 'directory_listing', withdrawable: true);

  const ConsentPurpose({required this.id, required this.withdrawable});

  /// The `purposeId` written to `users/{uid}/consents/{purposeId}`.
  final String id;

  /// Whether the member may turn it off here. The two that cannot are not
  /// "locked" — they are the basis of holding an account at all, and the UI
  /// says so and names account deletion as the way out (docs/12 §4).
  final bool withdrawable;

  /// Version of the **purpose definition**, per docs/04 §7. Bump this in the
  /// same commit as any material change to [title] or [notice] — the bump is
  /// what triggers re-consent. All five start at 1.
  int get version => 1;

  String title(AppLocalizations l10n) => switch (this) {
    ConsentPurpose.membershipRecord => l10n.consentPurposeMembershipTitle,
    ConsentPurpose.ageDeclaration => l10n.consentPurposeAgeTitle,
    ConsentPurpose.pushNotifications => l10n.consentPurposePushTitle,
    ConsentPurpose.galleryAppearance => l10n.consentPurposeGalleryTitle,
    ConsentPurpose.directoryListing => l10n.consentPurposeDirectoryTitle,
  };

  /// The itemised, plain-language notice (DPDP Rule 3): what we collect and
  /// why, for this purpose alone.
  String notice(AppLocalizations l10n) => switch (this) {
    ConsentPurpose.membershipRecord => l10n.consentPurposeMembershipNotice,
    ConsentPurpose.ageDeclaration => l10n.consentPurposeAgeNotice,
    ConsentPurpose.pushNotifications => l10n.consentPurposePushNotice,
    ConsentPurpose.galleryAppearance => l10n.consentPurposeGalleryNotice,
    ConsentPurpose.directoryListing => l10n.consentPurposeDirectoryNotice,
  };

  /// The exact string sent to `setConsent` as `noticeText`, and therefore the
  /// exact string the server hashes.
  ///
  /// It is the title and the notice joined by a newline because those two
  /// strings — and nothing else — are what the card renders verbatim. Adding
  /// chrome copy here, or rendering something not included here, would break
  /// the one property that makes the record evidence.
  String evidenceText(AppLocalizations l10n) =>
      '${title(l10n)}\n${notice(l10n)}';
}
