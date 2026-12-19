// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../finance/finance_widgets.dart';
import 'client_data.dart';
import 'client_strings.dart';
import 'client_widgets.dart';

/// The web's «تنبيه» card: the client's projects that need somebody, with the
/// open count on the heading row.
///
/// The web computes this from the project rows it has already read - there is
/// no attention endpoint - so the desktop reads the same rows and applies the
/// same rule ([ClientProject.needsAttention]: not archived, and On Hold or
/// Delayed). The count in the chip is the number of rows under it, so the chip
/// and the list cannot disagree.
class ClientAttentionCard extends StatelessWidget {
  const ClientAttentionCard({
    super.key,
    required this.items,
    required this.loading,
    required this.arabic,
  });

  final List<ClientProject> items;
  final bool loading;
  final bool arabic;

  String _t(Word w) => arabic ? w.ar : w.en;

  @override
  Widget build(BuildContext context) => FinancePanel(
    eyebrow: _t(Cl.attention),
    title: _t(Cl.attentionTitle),
    // The count is the web's own English, and an Arabic paragraph would lay a
    // Latin word and a number out in the paragraph's direction; the isolates
    // pin it left to right the way the web draws it.
    trailing: FinanceCountChip('\u2066${items.length} open\u2069'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _t(Cl.attentionScope),
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.6,
            color: DesktopTokens.meta,
          ),
        ),
        const SizedBox(height: DesktopTokens.space16),
        if (loading)
          Text(
            _t(Cl.loading),
            style: const TextStyle(fontSize: 13, color: DesktopTokens.meta),
          )
        else if (items.isEmpty) ...[
          Text(
            _t(Cl.attentionEmptyTitle),
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: DesktopTokens.ink,
            ),
          ),
          const SizedBox(height: DesktopTokens.space8),
          Text(
            _t(Cl.attentionEmptyBody),
            style: const TextStyle(
              fontSize: 13,
              height: 1.7,
              color: DesktopTokens.meta,
            ),
          ),
        ] else
          for (final project in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: DesktopTokens.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: DesktopTokens.space12),
                  ClientChip(
                    clientProjectStatusLabel(project.status, arabic),
                    tone: ClientChipTone.warning,
                  ),
                ],
              ),
            ),
      ],
    ),
  );
}
