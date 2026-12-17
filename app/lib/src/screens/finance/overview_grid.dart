// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';

class OverviewCard {
  const OverviewCard({
    required this.title,
    required this.description,
    required this.footer,
    this.onPressed,
  });

  final String title;
  final String description;
  final String footer;
  final VoidCallback? onPressed;
}

class OverviewGrid extends StatelessWidget {
  const OverviewGrid({super.key, required this.cards});

  final List<OverviewCard> cards;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 720
          ? 3
          : box.maxWidth >= 480
          ? 2
          : 1;
      return GridView.builder(
        padding: EdgeInsets.zero,
        primary: false,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: DesktopTokens.space20,
          crossAxisSpacing: DesktopTokens.space20,
          mainAxisExtent: 195,
        ),
        itemCount: cards.length,
        itemBuilder: (context, i) => _Card(card: cards[i]),
      );
    },
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.card});
  final OverviewCard card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: DesktopTokens.raised,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: card.onPressed,
        child: Padding(
          padding: const EdgeInsets.all(DesktopTokens.space24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(card.title, style: theme.textTheme.titleLarge),
              const SizedBox(height: DesktopTokens.space20),
              Expanded(
                child: Text(
                  card.description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: DesktopTokens.meta,
                  ),
                ),
              ),
              const Divider(height: 1, color: DesktopTokens.hairline),
              const SizedBox(height: DesktopTokens.space8),
              Text(card.footer, style: theme.textTheme.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}
