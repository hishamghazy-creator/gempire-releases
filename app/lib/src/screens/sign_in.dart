import 'package:flutter/material.dart';

import '../app_state.dart';
import '../strings.dart';
import '../theme.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.app});
  final AppState app;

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
                  const Text(Ar.appName, style: TextStyle(color: ErpTheme.gold, fontSize: 22, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text(Ar.signInHint, style: TextStyle(color: ErpTheme.dim, fontSize: 13)),
                  const SizedBox(height: 22),
                  TextField(controller: _server, decoration: const InputDecoration(labelText: Ar.server)),
                  const SizedBox(height: 12),
                  TextField(controller: _email, decoration: const InputDecoration(labelText: Ar.email), autofillHints: const [AutofillHints.email]),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    obscuringCharacter: '*',  // the bundled Arabic face has no bullet (U+2022)
                    decoration: const InputDecoration(labelText: Ar.password),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: widget.app.busy ? null : _submit,
                    child: Text(widget.app.busy ? '...' : Ar.signIn),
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
