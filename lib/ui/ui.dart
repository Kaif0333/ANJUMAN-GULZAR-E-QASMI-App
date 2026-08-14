/// THE MATERIAL BARREL.
///
/// This is the **only** file in the project permitted to import
/// `package:flutter/material.dart`. Everything else imports
/// `package:anjuman_gulzar_e_qasmi/ui/ui.dart`.
///
/// Why: as of 7 Apr 2026 Flutter froze `material` and `cupertino` in the SDK and
/// is re-releasing them as the standalone `material_ui` / `cupertino_ui`
/// packages; `package:flutter/material.dart` already emits a deprecation
/// warning, and the libraries will eventually be removed from the SDK.
/// See docs/16-RESEARCH-FINDINGS.md §B and docs/adr/0010.
///
/// When that migration lands, this file is the single edit:
///   export 'package:material_ui/material_ui.dart';
///
/// Enforced by a CI grep — any other file importing material.dart fails the build.
library;

/// The `hide` list is load-bearing, not stylistic (ADR-0010).
///
/// * `Colors`, `Theme` — the palette must resolve through `AGQColors` /
///   `AGQTheme`. If `Colors.red` and `Theme.of(context).primaryColor` are in
///   scope, a raw Material colour eventually lands in a widget and the brand
///   ramp is silently bypassed. Prohibition #6 of the execution contract.
/// * `Card`, `Chip`, `ListTile`, `Divider` — each imposes a fixed or minimum
///   height. Nastaliq needs unbounded vertical space; put Urdu inside a
///   `ListTile` and the descenders clip. Use the project's own surfaces.
///
/// Removing a name from this list is an architectural change and needs an ADR.
export 'package:flutter/material.dart'
    hide Card, Chip, ListTile, Divider, Colors, Theme;

/// ONE Cupertino symbol, and mechanically required.
///
/// `material.dart` does not re-export `CupertinoLocalizations`, and
/// `flutter_localizations` exports only `GlobalCupertinoLocalizations`. A
/// delegate has to name the exact type it serves — `Localizations` resolves
/// per `delegate.type` — so `lib/core/l10n` cannot give Roman Urdu Latin
/// Cupertino chrome without this name in scope. Kept here rather than letting
/// one file import `package:flutter/cupertino.dart` directly, which is the
/// whole point of the barrel (ADR-0010).
export 'package:flutter/cupertino.dart' show CupertinoLocalizations;

/// Selected `services` symbols. Kept to an explicit allow-list so the surface
/// stays reviewable rather than becoming a second unbounded barrel.
export 'package:flutter/services.dart'
    show
        Clipboard,
        ClipboardData,
        DeviceOrientation,
        FilteringTextInputFormatter,
        HapticFeedback,
        LengthLimitingTextInputFormatter,
        SystemChrome,
        SystemUiOverlayStyle,
        TextInputFormatter,
        appFlavor,
        rootBundle;
