abstract final class AppStrings {
  static const name = 'AutiSense';
  static const tagline = 'Support. Screen, Guide.';
  static const disclaimer =
      'This application is a screening and support tool. It does not provide a clinical diagnosis.';
  static const ageError =
      'This app is designed for children aged 2 to 6 years.';
}

enum AppLanguage {
  english('English'),
  urdu('Urdu / اردو');

  const AppLanguage(this.label);
  final String label;
}
