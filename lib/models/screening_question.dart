enum ScreeningDomain { social, speech, cognitive, motor }

class ScreeningQuestion {
  const ScreeningQuestion({
    required this.number,
    required this.domain,
    required this.text,
    this.riskResponse = true,
  });
  String get id =>
      '${domain.name}_${((number - 1) % 10 + 1).toString().padLeft(2, '0')}';
  final int number;
  final ScreeningDomain domain;
  final String text;
  final bool riskResponse;
}
