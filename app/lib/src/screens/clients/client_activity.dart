// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../finance/finance_widgets.dart';
import 'client_data.dart';
import 'client_strings.dart';
import 'client_widgets.dart';

/// The web's «المساءلة» card: the client's audit trail, newest first.
///
/// One row per event, in the web's own three parts: when it happened, what
/// happened (the action code in the web's English wording), and who did it.
/// The event's reason, when the server sent one, is the row's second line.
class ClientActivityCard extends StatelessWidget {
  const ClientActivityCard({
    super.key,
    required this.events,
    required this.loading,
    required this.arabic,
  });

  final List<ClientAuditEvent> events;
  final bool loading;
  final bool arabic;

  String _t(Word w) => arabic ? w.ar : w.en;

  @override
  Widget build(BuildContext context) => FinancePanel(
    eyebrow: _t(Cl.accountability),
    title: _t(Cl.activity),
    trailing: FinanceCountChip('\u2066${events.length} events\u2069'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loading)
          Text(
            _t(Cl.loading),
            style: const TextStyle(fontSize: 13, color: DesktopTokens.meta),
          )
        else if (events.isEmpty)
          Text(
            _t(Cl.noActivity),
            style: const TextStyle(
              fontSize: 13,
              height: 1.7,
              color: DesktopTokens.meta,
            ),
          )
        else
          for (final event in events)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 190,
                    child: Text(
                      clientDateTime(
                        DateTime.tryParse(event.occurredAt),
                        arabic,
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.6,
                        color: DesktopTokens.meta,
                      ),
                    ),
                  ),
                  const SizedBox(width: DesktopTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auditActionLabel(event.action),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1.5,
                            color: DesktopTokens.ink,
                          ),
                        ),
                        if (event.reason != null &&
                            event.reason!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            event.reason!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.5,
                              color: DesktopTokens.secondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: DesktopTokens.space12),
                  Text(
                    auditActorLabel(event),
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.6,
                      color: DesktopTokens.meta,
                    ),
                  ),
                ],
              ),
            ),
      ],
    ),
  );
}
