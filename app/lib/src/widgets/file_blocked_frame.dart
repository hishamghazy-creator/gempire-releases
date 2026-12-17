import 'package:flutter/material.dart';

import '../theme.dart';

/// Shared frame for local data recovery. The caller supplies the cause,
/// guidance and only the actions that are safe for that cause.
class FileBlockedFrame extends StatelessWidget {
  const FileBlockedFrame({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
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
                    const Icon(
                      Icons.lock_outline,
                      size: 20,
                      color: ErpTheme.gold,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: ErpTheme.gold,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                ...children,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
