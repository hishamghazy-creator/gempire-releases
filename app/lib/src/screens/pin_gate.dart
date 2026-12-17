import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../secure_store.dart';
import '../strings.dart';
import '../theme.dart';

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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(Ar.pinTooShort)));
      return;
    }
    if (_creating) {
      if (pin != _confirm.text.trim()) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(Ar.pinMismatch)));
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
                    _creating ? Ar.pinChooseHint : Ar.pinEnterHint,
                    style: const TextStyle(color: ErpTheme.dim, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _pin,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: Ar.pin),
                    onSubmitted: (_) => _creating ? null : _submit(),
                  ),
                  if (_creating) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _confirm,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: Ar.pinRepeat),
                      onSubmitted: (_) => _submit(),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: widget.app.busy ? null : _submit,
                    child: Text(_creating ? Ar.setPinOpen : Ar.open),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: widget.app.busy ? null : () => widget.app.signOut(),
                    child: const Text(Ar.signOut, style: TextStyle(color: ErpTheme.dim, fontSize: 12)),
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
    final mismatch = failure is SchemaMismatchException ? failure as SchemaMismatchException : null;
    // The PIN was accepted and this file is not the one it opens. By
    // construction a wrong PIN never gets this far, and the file cannot say
    // whether it belongs to another account or is damaged, so the copy says
    // both and claims neither.
    final keyMismatch = failure is StoreKeyException;
    // An earlier build's PIN record is still on this PC: the data is there and
    // this build cannot open it.
    final legacy = failure is LegacyPinRecordException;
    return Scaffold(
      backgroundColor: ErpTheme.bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            color: ErpTheme.card,
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.lock_outline, size: 20, color: ErpTheme.gold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(Ar.fileBlockedTitle,
                            style: const TextStyle(color: ErpTheme.gold, fontSize: 17, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    tooNew != null
                        ? Ar.fileNewerBody
                        : mismatch != null
                            ? Ar.fileMismatchBody
                            : legacy
                                ? Ar.fileLegacyBody
                                : Ar.fileKeyBody,
                    style: const TextStyle(color: ErpTheme.text, fontSize: 13.5, height: 1.6),
                  ),
                  const SizedBox(height: 10),
                  // The one sentence that must not be missed or softened.
                  Text(Ar.fileNothingChanged,
                      style: const TextStyle(color: ErpTheme.green, fontSize: 13, height: 1.6)),
                  const SizedBox(height: 16),
                  if (tooNew != null) ...[
                    _Number(label: Ar.fileVersionsLabel, value: '${tooNew.fileVersion}'),
                    const SizedBox(height: 6),
                    _Number(label: Ar.fileBuildLabel, value: '${tooNew.buildVersion}'),
                  ],
                  if (mismatch != null) ...[
                    _Number(label: Ar.fileTableLabel, value: mismatch.table),
                    const SizedBox(height: 6),
                    _Number(label: Ar.fileMissingLabel, value: mismatch.missing.join(' · ')),
                  ],
                  const SizedBox(height: 16),
                  Text(legacy
                      ? Ar.fileLegacyAdvice
                      : keyMismatch
                          ? Ar.fileKeyAdvice
                          : Ar.fileAdvice,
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
                      if (!keyMismatch && !legacy)
                        ElevatedButton(
                          onPressed: screen.onUpdateProgram ?? () => _say(context, Ar.fileUpdateHint),
                          child: const Text(Ar.updateProgram),
                        ),
                      keyMismatch || legacy
                          ? ElevatedButton(
                              onPressed: screen.onTellAdministrator ?? () => _say(context, Ar.fileAdminHint),
                              child: const Text(Ar.tellAdmin),
                            )
                          : OutlinedButton(
                              onPressed: screen.onTellAdministrator ?? () => _say(context, Ar.fileAdminHint),
                              child: const Text(Ar.tellAdmin),
                            ),
                      // The updater's rollback skip list can leave the newer
                      // build installed but not offered; that is the one case
                      // where opening it anyway is the right way out.
                      if (screen.onInstallAnyway != null)
                        TextButton(onPressed: screen.onInstallAnyway, child: const Text(Ar.installAnyway)),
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
                      child: const Text(Ar.startFresh, style: TextStyle(color: ErpTheme.gold, fontSize: 12.5)),
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: app.busy ? null : () => app.signOut(),
                      child: const Text(Ar.signOut, style: TextStyle(color: ErpTheme.dim, fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The way out of a PC this build can never open. The warning names what is
  /// lost - the queue goes with the file - and nothing happens without it.
  Future<void> _startFresh(BuildContext context) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ErpTheme.card,
        title: const Text(Ar.startFreshTitle, style: TextStyle(fontSize: 15)),
        content: const Text(Ar.startFreshBody, style: TextStyle(fontSize: 13, height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text(Ar.stay)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text(Ar.startFreshConfirm)),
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
