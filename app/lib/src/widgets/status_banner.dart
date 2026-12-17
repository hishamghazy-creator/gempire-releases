import 'package:flutter/material.dart';

import '../theme.dart';

/// The one-line banner a screen puts at the top when the app has something to
/// say about what just happened (a failed sync, an expired session). It is
/// shared so the board and the list cannot drift apart in how they say it.
class StatusBanner extends StatelessWidget {
  const StatusBanner({super.key, required this.text, this.color = ErpTheme.red});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 12.5)),
      );
}
