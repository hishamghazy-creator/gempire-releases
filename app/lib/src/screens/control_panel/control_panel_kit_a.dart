// The field, the wide first-column cell and the two sentences the six
// money-and-access pages share. Kept as its own file on purpose: the
// control-panel B pages brought a second kit of their own (control_panel_kit
// .dart) with a different CpField and its own cpWhen, written independently
// against the same pages. The two were merged into one tree here, and neither
// was rewritten to suit the other, so each set of pages keeps the kit it was
// built and tested with. Unifying them is a design decision, not a merge.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../strings.dart' show arDate;

/// The small pieces the control-panel pages share: a labelled field with the
/// web's own placeholder, the date-and-time form the audit and account tables
/// print, and the sentence a failed call is worth.
///
/// Kept in one place so the six pages cannot drift into six spellings of the
/// same thing.

/// A labelled text field with a placeholder, the way the web's own forms draw
/// one. [FinanceField] has no placeholder, and the web's forms use theirs to
/// say what belongs in the box ("مثال: مصمم أول، مدير حساب...").
class CpField extends StatelessWidget {
  const CpField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.number = false,
    this.enabled = true,
    this.onSubmitted,
  });

  final String label;
  final String? hint;
  final TextEditingController controller;
  final bool number;
  final bool enabled;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: DesktopTokens.hairline),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: DesktopTokens.secondary,
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: SizedBox(
            height: 49,
            child: TextField(
              controller: controller,
              enabled: enabled,
              keyboardType: number ? TextInputType.number : TextInputType.text,
              onSubmitted: onSubmitted,
              style: const TextStyle(color: DesktopTokens.ink, fontSize: 15),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(
                  color: DesktopTokens.meta,
                  fontSize: 14,
                ),
                filled: true,
                fillColor: colors.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                border: outline,
                enabledBorder: outline,
                focusedBorder: outline.copyWith(
                  borderSide: BorderSide(color: colors.primary),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The web prints a moment as "19 ديسمبر 2026، 11:43 م". Arabic keeps the day
/// and month it already uses across the app; English spells the same instant
/// the same way the rest of the shell does.
String cpWhen(String? iso, bool rtl) {
  if (iso == null || iso.isEmpty) return '';
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  final hour12 = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  if (rtl) {
    return '${arDate(iso)}، $hour12:$minute ${date.hour < 12 ? 'ص' : 'م'}';
  }
  return '${arDate(iso)} $hour12:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
}

/// One sentence for a call that did not land. The server's own words win when
/// it sent any; otherwise the kind of failure decides the sentence.
String cpFailure(ApiResult result, String what, {required bool rtl}) {
  if (result.message != null && result.message!.isNotEmpty) return result.message!;
  return switch (result.kind) {
    ApiResultKind.offline => rtl
        ? 'لا يوجد اتصال. تعذّر تحميل $what.'
        : 'No connection. Could not load $what.',
    ApiResultKind.unauthorized => rtl
        ? 'الجلسة انتهت. سجّل الدخول تاني.'
        : 'Your session ended. Sign in again.',
    ApiResultKind.notFound => rtl
        ? '$what مش موجود على السيرفر.'
        : '$what is not on the server.',
    ApiResultKind.locked => rtl
        ? 'البرنامج مقفول. افتحه الأول.'
        : 'The app is locked. Open it first.',
    _ => rtl
        ? 'السيرفر رفض الطلب${result.status == null ? '' : ' (${result.status})'}.'
        : 'The server refused the request${result.status == null ? '' : ' (${result.status})'}.',
  };
}

/// A first-column cell with room to breathe.
///
/// A [DataTable] sizes every column to its content, so a short name squeezes
/// the column the eye reads first and the rows crowd to one edge. The web
/// gives that column a real width; this does the same for every table in the
/// control-panel group, from one place, so the pages cannot drift apart.
class CpWide extends StatelessWidget {
  const CpWide(this.child, {super.key, this.width = 300});

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: width, child: child);
}
