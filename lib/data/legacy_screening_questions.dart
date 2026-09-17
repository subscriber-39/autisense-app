import '../models/screening_question.dart';

abstract final class LegacyScreeningQuestions {
  static const version = 'development-v1';
  static const notice =
      'Project placeholder questions — not clinically approved or validated.';
  static final List<ScreeningQuestion> all = List.unmodifiable([
    for (final entry in _content.entries)
      for (var index = 0; index < entry.value.length; index++)
        ScreeningQuestion(
          number: entry.key.index * 10 + index + 1,
          domain: entry.key,
          text: entry.value[index],
        ),
  ]);
  // Original development-only wording. All Yes answers count as one test point.
  // These observations are not specific to autism and must not guide diagnosis.
  static const _content = <ScreeningDomain, List<String>>{
    ScreeningDomain.social: [
      'Does your child often prefer playing alone when familiar children are nearby?',
      'Does your child often find it difficult to take turns in a simple game?',
      'Does your child rarely bring an object to you just to share interest?',
      'Does your child often avoid joining familiar group play?',
      'Does your child rarely look toward something you point out?',
      'Does your child often need extra help to greet familiar people?',
      'Does your child rarely copy a playful action you demonstrate?',
      'Does your child often find changes in a shared play routine difficult?',
      'Does your child rarely invite you to join an activity they enjoy?',
      'Does your child often find it difficult to share attention during play?',
    ],
    ScreeningDomain.speech: [
      'Does your child often need help communicating what they want?',
      'Does your child rarely use gestures to support communication?',
      'Does your child often find it difficult to respond to a familiar spoken request?',
      'Does your child often repeat a phrase without an obvious connection to the activity?',
      'Does your child rarely start a communication exchange with you?',
      'Does your child often find back-and-forth communication difficult?',
      'Does your child often need extra time to respond when spoken to?',
      'Does your child rarely use words or gestures to ask for help?',
      'Does your child often find it difficult to show that they understand a simple question?',
      'Does your child often become frustrated when trying to communicate?',
    ],
    ScreeningDomain.cognitive: [
      'Does your child often need extra help matching two similar objects?',
      'Does your child often find a new simple puzzle difficult to explore?',
      'Does your child often need repeated demonstrations of a familiar task?',
      'Does your child often find it difficult to switch between two play activities?',
      'Does your child rarely explore a new toy in different ways?',
      'Does your child often need extra help following two familiar steps?',
      'Does your child often become upset when an expected routine changes?',
      'Does your child often focus on one part of a toy for a long time?',
      'Does your child rarely engage in simple pretend play?',
      'Does your child often need extra support sorting familiar objects?',
    ],
    ScreeningDomain.motor: [
      'Does your child often need extra help handling small play objects?',
      'Does your child often find it difficult to copy a simple hand movement?',
      'Does your child often avoid play that involves balance?',
      'Does your child often need support when trying a new movement activity?',
      'Does your child often find it difficult to roll a ball toward another person?',
      'Does your child often avoid activities involving crayons or drawing?',
      'Does your child often repeat the same body movement during play?',
      'Does your child often find it difficult to coordinate both hands in a task?',
      'Does your child often need extra help stacking play blocks?',
      'Does your child often find movement transitions, such as sitting to standing, difficult?',
    ],
  };
}
