import 'package:flutter/material.dart';

import '../app_state.dart';
import '../strings.dart';
import '../theme.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.app, this.onBack});

  final AppState app;

  /// Shown only when there is somewhere to go back to: the session expired
  /// under a file that is still open, and the page behind this screen is still
  /// there. Null on the first sign-in on this PC, where there is nothing behind
  /// it and the way forward is the PIN gate.
  final VoidCallback? onBack;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final TextEditingController _server = TextEditingController(text: widget.app.server);
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _server.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    await widget.app.signIn(
      email: _email.text.trim(),
      password: _password.text,
      serverAddress: _server.text.trim(),
    );
    if (mounted && widget.app.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(arAppMessage(widget.app.error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    // A Scaffold, not a bare Center: the message this screen shows when the
    // sign-in is turned down needs somewhere to appear, and a screen with no
    // Scaffold has nothing to present it to.
    return Scaffold(
      backgroundColor: ErpTheme.bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            color: ErpTheme.card,
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(En.tr(Ar.appName, En.appName), style: TextStyle(color: ErpTheme.gold, fontSize: 22, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(En.tr(Ar.signInHint, En.signInHint), style: TextStyle(color: ErpTheme.dim, fontSize: 13)),
                  const SizedBox(height: 22),
                  TextField(controller: _server, decoration: InputDecoration(labelText: En.tr(Ar.server, En.server))),
                  const SizedBox(height: 12),
                  TextField(controller: _email, decoration: InputDecoration(labelText: En.tr(Ar.email, En.email)), autofillHints: const [AutofillHints.email]),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    obscuringCharacter: '*',  // the bundled Arabic face has no bullet (U+2022)
                    decoration: InputDecoration(labelText: En.tr(Ar.password, En.password)),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: widget.app.busy ? null : _submit,
                    child: Text(widget.app.busy ? '...' : En.tr(Ar.signIn, En.signIn)),
                  ),
                  if (widget.onBack != null) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: widget.app.busy ? null : widget.onBack,
                      child: Text(En.tr(Ar.stay, En.stay), style: TextStyle(color: ErpTheme.dim, fontSize: 12)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
