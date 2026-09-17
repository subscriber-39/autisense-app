import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

import 'catalog.g.dart';

/// ARB catalog delegate. English source messages are stable lookup keys.
/// Rebuild catalog.g.dart using `node tool/build_localizations.cjs`.
class CareLocalizations {
  const CareLocalizations(this.locale);
  final Locale locale;
  static const delegate = _CareDelegate();
  String text(String source) {
    if (locale.languageCode != 'ur') return source;
    final direct = urCatalog[source];
    if (direct != null) return direct;
    for (final entry in urCatalog.entries.where((e) => e.key.contains('{'))) {
      final names = RegExp(r'\{\w+\}')
          .allMatches(entry.key)
          .map((m) => m.group(0)!)
          .toList();
      var pattern = RegExp.escape(entry.key);
      for (final name in names) {
        pattern = pattern.replaceFirst(RegExp.escape(name), '(.+?)');
      }
      final match = RegExp('^$pattern\$').firstMatch(source);
      if (match != null) {
        final values = <String, String>{
          for (var i = 0; i < names.length; i++) names[i]: match.group(i + 1)!,
        };
        // Substitute once: braces inside a name/value are data, not templates.
        return entry.value.replaceAllMapped(
          RegExp(r'\{\w+\}'),
          (token) => values[token.group(0)] ?? token.group(0)!,
        );
      }
    }
    return source; // Explicit English fallback for unreviewed clinical content.
  }
}

class _CareDelegate extends LocalizationsDelegate<CareLocalizations> {
  const _CareDelegate();
  @override
  bool isSupported(Locale locale) => ['en', 'ur'].contains(locale.languageCode);
  @override
  Future<CareLocalizations> load(Locale locale) =>
      SynchronousFuture(CareLocalizations(locale));
  @override
  bool shouldReload(_CareDelegate old) => false;
}

extension CareTranslation on BuildContext {
  String tr(String source) =>
      (Localizations.of<CareLocalizations>(this, CareLocalizations) ??
              const CareLocalizations(Locale('en')))
          .text(source);
  String number(num value) =>
      NumberFormat.decimalPattern(Localizations.localeOf(this).languageCode)
          .format(value);
  String date(DateTime value) =>
      DateFormat.yMMMd(Localizations.localeOf(this).languageCode)
          .format(value.toLocal());
}

/// Shared copy boundary used by existing screens while preserving their APIs.
class AppText extends StatelessWidget {
  const AppText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.semanticsLabel,
  });
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final String? semanticsLabel;
  @override
  Widget build(BuildContext context) {
    final translated = context.tr(data);
    return Text(
      translated,
      // Authoritative English fallback must not inherit paragraph-level RTL.
      textDirection:
          RegExp(r'[A-Za-z]').hasMatch(translated) &&
              !RegExp(r'[\u0600-\u06ff]').hasMatch(translated)
          ? TextDirection.ltr
          : null,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
      semanticsLabel: semanticsLabel == null
          ? null
          : context.tr(semanticsLabel!),
    );
  }
}
