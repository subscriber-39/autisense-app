import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../core/constants/app_strings.dart';
import '../state/app_state.dart';

class LanguageSelector extends StatelessWidget {
  const LanguageSelector({super.key});
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return DropdownButton<AppLanguage>(
      value: state.language,
      isExpanded: true,
      underline: const SizedBox(),
      items: AppLanguage.values
          .map(
            (language) => DropdownMenuItem(
              value: language,
              child: AppText(language.label),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value != null) state.setLanguage(value);
      },
    );
  }
}
