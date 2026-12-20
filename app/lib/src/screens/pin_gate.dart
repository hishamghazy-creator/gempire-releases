import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../secure_store.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/file_blocked_frame.dart';

/// The PIN is what opens the encrypted local database on this PC. It is not
/// the account password: it protects the copy on this machine, which is what
/// matters on a shared office desktop.
class PinGateScreen extends StatefulWidget {
  const PinGateScreen({
    super.key,
    required this.app,
    this.onUpdateProgram,
    this.onTellAdministrator,
    this.onInstallAnyway,
  });
  final AppState app;

  /// The Windows slice's actions. The gate is where a person needs them, so it
  /// is where they are offered; each is shown only when it exists.
  final VoidCallback? onUpdateProgram;
  final VoidCallback? onTellAdministrator;
  final VoidCallback? onInstallAnyway;

  @override
  State<PinGateScreen> createState() => _PinGateScreenState();
}

class _PinGateScreenState extends State<PinGateScreen> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    widget.app.secure.hasPin.then((has) {
      if (mounted) setState(() => _creating = !has);
    });
  }

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _pin.text.trim();
    if (pin.length < Ar.minPinDigits) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(En.tr(Ar.pinTooShort, En.pinTooShort(Ar.minPinDigits)))));
      return;
    }
    if (_creating) {
      if (pin != _confirm.text.trim()) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(En.tr(Ar.pinMismatch, En.pinMismatch))));
        return;
      }
      await widget.app.choosePin(pin);
    } else {
      await widget.app.unlock(pin);
    }
    if (mounted && widget.app.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(arAppMessage(widget.app.error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    // A Scaffold, not a bare Center: every message this screen shows (a PIN
    // that is too short, two entries that disagree, a PIN that does not open
    // the copy) needs somewhere to appear.
    final blocked = widget.app.fileBlocked;
    // Explicit types, not "anything that is not a version mismatch": a case
    // nobody has thought of yet must reach the ordinary error path, not a
    // confident sentence about the PIN.
    if (blocked is SchemaTooNewException ||
        blocked is SchemaMismatchException ||
        blocked is StoreKeyException ||
        blocked is WrongAccountFileException ||
        blocked is LegacyPinRecordException) {
      return _FileBlockedPanel(app: widget.app, failure: blocked!, screen: widget);
    }
    return Scaffold(
      backgroundColor: ErpTheme.bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Card(
            color: ErpTheme.card,
            child: Padding(
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(widget.app.userName, style: const TextStyle(color: ErpTheme.gold, fontSize: 17, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(
                    _creating ? En.tr(Ar.pinChooseHint, En.pinChooseHint) : En.tr(Ar.pinEnterHint, En.pinEnterHint),
                    style: const TextStyle(color: ErpTheme.dim, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _pin,
                    obscureText: true,
                    obscuringCharacter: '*',  // the bundled Arabic face has no bullet (U+2022)
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: En.tr(Ar.pin, En.pin)),
                    onSubmitted: (_) => _creating ? null : _submit(),
                  ),
                  if (_creating) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _confirm,
                      obscureText: true,
                      obscuringCharacter: '*',  // the bundled Arabic face has no bullet (U+2022)
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: En.tr(Ar.pinRepeat, En.pinRepeat)),
                      onSubmitted: (_) => _submit(),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: widget.app.busy ? null : _submit,
                    child: Text(_creating ? En.tr(Ar.setPinOpen, En.setPinOpen) : En.tr(Ar.open, En.open)),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: widget.app.busy ? null : () => widget.app.signOut(),
                    child: Text(En.tr(Ar.signOut, En.signOut), style: TextStyle(color: ErpTheme.dim, fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A file this build cannot open: written by a newer version, or its tables no
/// longer have the columns this one reads. The file is untouched, so the panel
/// says that first, gives the numbers a person can read out to an
/// administrator, and offers the two ways out. It is never a snackbar: a gate
/// that will not open must not explain itself in a message that disappears.
class _FileBlockedPanel extends StatelessWidget {
  const _FileBlockedPanel({required this.app, required this.failure, required this.screen});
  final AppState app;
  final Exception failure;
  final PinGateScreen screen;

  @override
  Widget build(BuildContext context) {
    final tooNew = failure is SchemaTooNewException ? failure as SchemaTooNewException : null;
    final offered = (app.update ?? app.rolledBackUpdate)?.manifest;
    final mismatch = failure is SchemaMismatchException ? failure as SchemaMismatchException : null;
    // The PIN was accepted and this file is not the one it opens. By
    // construction a wrong PIN never gets this far, and the file cannot say
    // whether it belongs to another account or is damaged, so the copy says
    // both and claims neither.
    // A file that belongs to another account on this PC is the same shape of
    // problem as a key that will not open it: the data is intact, this login
    // is not the one that owns it, and the way out is to sign in as that
    // person or start fresh here.
    final keyMismatch = failure is StoreKeyException || failure is WrongAccountFileException;
    // An earlier build's PIN record is still on this PC: the data is there and
    // this build cannot open it.
    final legacy = failure is LegacyPinRecordException;
    return FileBlockedFrame(
      title: En.tr(Ar.fileBlockedTitle, En.fileBlockedTitle),
      children: [
        const SizedBox(height: 14),
        Text(
          tooNew != null
              ? En.tr(Ar.fileNewerBody, En.fileNewerBody)
              : mismatch != null
                  ? En.tr(Ar.fileMismatchBody, En.fileMismatchBody)
                  : legacy
                      ? En.tr(Ar.fileLegacyBody, En.fileLegacyBody)
                      : En.tr(Ar.fileKeyBody, En.fileKeyBody),
          style: const TextStyle(color: ErpTheme.text, fontSize: 13.5, height: 1.6),
        ),
        const SizedBox(height: 10),
        // The one sentence that must not be missed or softened.
        Text(En.tr(Ar.fileNothingChanged, En.fileNothingChanged),
            style: const TextStyle(color: ErpTheme.green, fontSize: 13, height: 1.6)),
        const SizedBox(height: 16),
        if (tooNew != null) ...[
          if (offered != null) ...[
            Text(En.tr(Ar.updateOfferedVersion, En.updateOfferedVersion).replaceAll('{version}', '\u2066${offered.display}\u2069'),
                style: const TextStyle(color: ErpTheme.gold, fontSize: 13)),
            const SizedBox(height: 10),
          ],
          _Number(label: En.tr(Ar.fileVersionsLabel, En.fileVersionsLabel), value: '${tooNew.fileVersion}'),
          const SizedBox(height: 6),
          _Number(label: En.tr(Ar.fileBuildLabel, En.fileBuildLabel), value: '${tooNew.buildVersion}'),
        ],
        if (mismatch != null) ...[
          _Number(label: En.tr(Ar.fileTableLabel, En.fileTableLabel), value: mismatch.table),
          const SizedBox(height: 6),
          _Number(label: En.tr(Ar.fileMissingLabel, En.fileMissingLabel), value: mismatch.missing.join(' · ')),
        ],
        const SizedBox(height: 16),
        Text(legacy
            ? En.tr(Ar.fileLegacyAdvice, En.fileLegacyAdvice)
            : keyMismatch
                ? En.tr(Ar.fileKeyAdvice, En.fileKeyAdvice)
                : tooNew != null && offered != null
                    ? En.tr(Ar.fileOfferedUpdateAdvice, En.fileOfferedUpdateAdvice)
                    : En.tr(Ar.fileAdvice, En.fileAdvice),
            style: const TextStyle(color: ErpTheme.dim, fontSize: 12.5, height: 1.6)),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            // Updating the program is a way out of a version
            // mismatch only. For a file this key cannot open, and for
            // a PC still carrying the earlier build's record, it is
            // not the answer, so it is not offered there.
            if (!keyMismatch && !legacy && (tooNew == null || screen.onInstallAnyway == null))
              ElevatedButton(
                onPressed: screen.onUpdateProgram ?? () => _say(context, En.tr(Ar.fileUpdateHint, En.fileUpdateHint)),
                child: Text(En.tr(Ar.updateProgram, En.updateProgram)),
              ),
            keyMismatch || legacy
                ? ElevatedButton(
                    onPressed: screen.onTellAdministrator ?? () => _say(context, En.tr(Ar.fileAdminHint, En.fileAdminHint)),
                    child: Text(En.tr(Ar.tellAdmin, En.tellAdmin)),
                  )
                : OutlinedButton(
                    onPressed: screen.onTellAdministrator ?? () => _say(context, En.tr(Ar.fileAdminHint, En.fileAdminHint)),
                    child: Text(En.tr(Ar.tellAdmin, En.tellAdmin)),
                  ),
            // The offer is a way to try a newer build, not a guarantee that
            // this exact build wrote the file or can open it.
            if (tooNew != null && screen.onInstallAnyway != null)
              ElevatedButton(onPressed: screen.onInstallAnyway,
                  child: Text(En.tr(Ar.installOfferedVersion, En.installOfferedVersion))),
          ],
        ),
        if (app.error != null) ...[
          const SizedBox(height: 10),
          Text(arAppMessage(app.error),
              style: const TextStyle(color: ErpTheme.red, fontSize: 12.5, height: 1.6)),
        ],
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: app.busy ? null : () => _startFresh(context),
            child: Text(En.tr(Ar.startFresh, En.startFresh), style: TextStyle(color: ErpTheme.gold, fontSize: 12.5)),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: app.busy ? null : () => app.signOut(),
            child: Text(En.tr(Ar.signOut, En.signOut), style: TextStyle(color: ErpTheme.dim, fontSize: 12)),
          ),
        ),
      ],
    );
  }

  /// The way out of a PC this build can never open. The warning names what is
  /// lost - the queue goes with the file - and nothing happens without it.
  Future<void> _startFresh(BuildContext context) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ErpTheme.card,
        title: Text(En.tr(Ar.startFreshTitle, En.startFreshTitle), style: TextStyle(fontSize: 15)),
        content: Text(En.tr(Ar.startFreshBody, En.startFreshBody), style: TextStyle(fontSize: 13, height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(En.tr(Ar.stay, En.stay))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(En.tr(Ar.startFreshConfirm, En.startFreshConfirm))),
        ],
      ),
    );
    if (go == true) await app.startFreshOnThisPc();
  }

  void _say(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _Number extends StatelessWidget {
  const _Number({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 170,
            child: Text(label, style: const TextStyle(color: ErpTheme.dim, fontSize: 12)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(color: ErpTheme.text, fontSize: 12.5)),
          ),
        ],
      );
}
