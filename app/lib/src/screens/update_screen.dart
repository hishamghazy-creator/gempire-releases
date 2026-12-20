import 'package:flutter/material.dart';

import '../app_state.dart';
import '../strings.dart';
import '../theme.dart';
import '../updater.dart';

/// Opened explicitly; finding an update never interrupts the page or the PIN.
Future<void> showUpdateScreen(BuildContext context, AppState app) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateScreen(app: app),
    );

class UpdateScreen extends StatelessWidget {
  const UpdateScreen({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) {
      final decision = app.update ?? app.rolledBackUpdate;
      final manifest = decision?.manifest;
      final skipped = decision?.canOverrideRollback ?? false;
      final mandatory = decision?.verdict == UpdateVerdict.mustUpdate;
      final phase = app.updatePhase;
      final downloading = phase == UpdatePhase.downloading;
      final busy = app.updateInstalling;
      final progress = app.updateProgress;
      final failure = app.updateError;
      final ready = manifest != null && !busy;
      final status = switch (phase) {
        UpdatePhase.downloading => Ar.updateDownloading,
        UpdatePhase.verifying => En.tr(Ar.updateVerifying, En.updateVerifying),
        UpdatePhase.handingOff => En.tr(Ar.updateInstalling, En.updateInstalling),
        UpdatePhase.idle when app.updateChecking => En.tr(Ar.updateChecking, En.updateChecking),
        UpdatePhase.idle when manifest == null => En.tr(Ar.updateNoOffer, En.updateNoOffer),
        UpdatePhase.idle when skipped => En.tr(Ar.updateRolledBack, En.updateRolledBack),
        UpdatePhase.idle when mandatory => En.tr(Ar.updateMustBody, En.updateMustBody),
        UpdatePhase.idle => En.tr(Ar.updateReadyTitle, En.updateReadyTitle),
      };

      return PopScope(
        canPop: !busy,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: ErpTheme.card,
            title: Row(
              children: [
                const Icon(
                  Icons.system_update_alt,
                  color: ErpTheme.gold,
                  size: 24,
                ),
                const SizedBox(width: 12),
                const Flexible(child: Text(Ar.updatesTitle)),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (manifest != null) ...[
                    Text(
                      Ar.updateOfferedVersion.replaceAll(
                        '{version}',
                        '\u2066${manifest.display}\u2069',
                      ),
                      style: const TextStyle(
                        color: ErpTheme.gold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (busy || failure == null)
                    Text(
                      status,
                      style: const TextStyle(color: ErpTheme.text, height: 1.6),
                    ),
                  if (busy) ...[
                    const SizedBox(height: 14),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: LinearProgressIndicator(
                        value: downloading ? progress : null,
                        minHeight: 6,
                      ),
                    ),
                    if (downloading && progress != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${(progress * 100).round()}%',
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: ErpTheme.dim),
                      ),
                    ],
                  ],
                  if (!busy && failure != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        failure,
                        style: const TextStyle(
                          color: ErpTheme.red,
                          height: 1.6,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              if (!busy)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(En.tr(Ar.updateClose, En.updateClose)),
                ),
              if (downloading)
                TextButton(
                  onPressed: app.cancelUpdateDownload,
                  child: Text(En.tr(Ar.updateCancelDownload, En.updateCancelDownload)),
                ),
              if (!busy && manifest == null)
                FilledButton(
                  style: FilledButton.styleFrom(foregroundColor: ErpTheme.bg),
                  onPressed: app.updateChecking ? null : app.checkForUpdates,
                  child: Text(En.tr(Ar.updateCheckNow, En.updateCheckNow)),
                ),
              if (ready)
                FilledButton(
                  style: FilledButton.styleFrom(foregroundColor: ErpTheme.bg),
                  onPressed: () => app.takeUpdate(
                    overrideRollback: skipped,
                    shown: manifest,
                  ),
                  child: Text(
                    failure != null
                        ? En.tr(Ar.updateRetry, En.updateRetry)
                        : skipped
                        ? En.tr(Ar.installAnyway, En.installAnyway)
                        : En.tr(Ar.updateInstallNow, En.updateInstallNow),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
