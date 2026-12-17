import 'package:flutter/material.dart';

import '../app_state.dart';
import '../strings.dart';
import '../theme.dart';

/// The PIN is what opens the encrypted local database on this PC. It is not
/// the account password: it protects the copy on this machine, which is what
/// matters on a shared office desktop.
class PinGateScreen extends StatefulWidget {
  const PinGateScreen({super.key, required this.app});
  final AppState app;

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
    if (pin.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('At least 4 digits.')));
      return;
    }
    if (_creating) {
      if (pin != _confirm.text.trim()) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The two PINs do not match.')));
        return;
      }
      await widget.app.choosePin(pin);
    } else {
      await widget.app.unlock(pin);
    }
    if (mounted && widget.app.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.app.error!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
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
    );
  }
}
