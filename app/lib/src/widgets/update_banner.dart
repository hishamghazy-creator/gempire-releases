/// The strip that tells the person a new version exists.
///
/// It is deliberately not a dialog: the update is never urgent enough to stop
/// someone in the middle of a task, and a dialog on top of a half-typed title
/// is how a person loses what they were writing. It sits above the screen, it
/// says which version, and it waits.
///
/// The one case where it does not offer "later" is a version that must not keep
/// running (withdrawn, or below the oldest one the server supports). Then the
/// strip says the update is required and stays.
library;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../screens/update_screen.dart';
import '../strings.dart';
import '../theme.dart';
import '../updater.dart';

class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final decision = app.update;
    final manifest = decision?.manifest;
    if (decision == null || manifest == null) {
      if (!app.updatesEnabled) return const SizedBox.shrink();
      // A quiet entry to the update screen, never an automatic rollback offer.
      return Material(
        color: ErpTheme.bg,
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: () => showUpdateScreen(context, app),
              child: Text(En.tr(Ar.updatesTitle, En.updatesTitle))),
        ),
      );
    }

    final required = decision.verdict == UpdateVerdict.mustUpdate;
    final accent = required ? ErpTheme.red : ErpTheme.gold;
    final body = (required ? Ar.updateMustBody : Ar.updateReadyBody)
        .replaceAll('{version}', manifest.display);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: ErpTheme.card,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: accent.withValues(alpha: 0.55))),
          ),
          child: Row(
            children: [
              Icon(required ? Icons.error_outline : Icons.system_update_alt,
                  size: 18, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      required ? Ar.updateMustTitle : Ar.updateReadyTitle,
                      style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(body,
                        style: const TextStyle(color: ErpTheme.dim, fontSize: 12, height: 1.5)),
                    if (app.updateInstalling) ...[
                      const SizedBox(height: 6),
                      Text(
                        app.updateProgress == null
                            ? En.tr(Ar.updateDownloading, En.updateDownloading)
                            : '${En.tr(Ar.updateDownloading, En.updateDownloading)} ${(app.updateProgress! * 100).round()}%',
                        style: const TextStyle(color: ErpTheme.text, fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(value: app.updateProgress, minHeight: 3),
                    ],
                    if (app.updateError != null) ...[
                      const SizedBox(height: 6),
                      Text(app.updateError!,
                          style: const TextStyle(color: ErpTheme.red, fontSize: 12, height: 1.5)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: () => showUpdateScreen(context, app),
                child: Text(En.tr(Ar.updateDetails, En.updateDetails)),
              ),
              if (!required) ...[
                const SizedBox(width: 6),
                TextButton(
                  onPressed: app.updateInstalling ? null : app.dismissUpdate,
                  child: Text(En.tr(Ar.updateLater, En.updateLater), style: TextStyle(color: ErpTheme.dim)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
