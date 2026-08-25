import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/widgets/glass_sheet.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../profile/data/profile_repository.dart';

/// The one-tap language switch (FR-065), as a public function so Settings and
/// the More tab open the *same* control rather than two that drift apart.
///
/// Each option renders in its own script and direction, exactly as at
/// onboarding: the Urdu option is always Urdu script and always RTL, whatever
/// the app is currently set to, because a member switching TO Urdu has to be
/// able to recognise it.
///
/// The choice is also mirrored to `users/{uid}.localePref` (docs/04 §3.1),
/// which is what the server reads when it addresses a member by email or
/// push. That write is fire-and-forget: the app has already switched, and a
/// member on bad wifi must not be told their language did not take.
void showLanguageSheet(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  showGlassSheet<void>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: AGQInsets.card,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.chooseLanguageTitle,
              style: AGQTypography.h3.copyWith(color: AGQColors.fg),
            ),
            const SizedBox(height: AGQSpacing.lg),
            for (final (lang, label, rtl) in [
              (AppLanguage.en, l10n.languageEnglish, false),
              (AppLanguage.ur, l10n.languageUrdu, true),
              (AppLanguage.urLatn, l10n.languageRomanUrdu, false),
            ])
              InkWell(
                onTap: () {
                  ref.read(localeControllerProvider.notifier).set(lang);
                  unawaited(
                    ref.read(profileRepositoryProvider).saveLanguage(lang),
                  );
                  Navigator.of(sheet).pop();
                },
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: AGQInsets.card,
                  alignment: AlignmentDirectional.centerStart,
                  child: Directionality(
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    child: Text(
                      label,
                      style: rtl
                          ? TextStyle(
                              fontFamily: AGQFonts.gulzar,
                              fontFamilyFallback: AGQFonts.fallback,
                              fontSize: 17,
                              height: 2.0,
                              color: AGQColors.fg,
                            )
                          : AGQTypography.body.copyWith(color: AGQColors.fg),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
