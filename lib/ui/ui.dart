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

export 'package:flutter/material.dart';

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
        appFlavor;
