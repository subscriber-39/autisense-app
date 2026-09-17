import '../models/screening_question.dart';

abstract final class ScreeningQuestions {
  static const version = 'autisense_screening_10x4_v1';
  static const notice =
      'Project screening rubric — non-diagnostic and not clinically validated.';
  static const count = 40, perDomain = 10;
  static const reverseItems = <ScreeningDomain, Set<int>>{
    ScreeningDomain.social: {9},
    ScreeningDomain.speech: {4, 7, 10},
    ScreeningDomain.cognitive: {4, 5, 10},
    ScreeningDomain.motor: {1, 3, 5, 7, 9},
  };
  static const intros = <ScreeningDomain, String>{
    ScreeningDomain.social: "This questionnaire asks about your child's social engagement and interaction with you and others. Answer based on your child's usual behavior. If you have seen the behavior only a few times but it is not typical, answer No.",
    ScreeningDomain.speech: "This questionnaire asks about your child's communication and language use. Answer based on your child's usual behavior, whether spoken words, gestures, or other communication.",
    ScreeningDomain.cognitive: "This questionnaire asks about your child's thinking, play, and adaptability. Answer based on your child's usual behavior.",
    ScreeningDomain.motor: "This questionnaire asks about your child's movement, coordination, and physical/sensory behaviors. Answer based on your child's usual behavior.",
  };
  static final List<ScreeningQuestion> all = List.unmodifiable([
    for (final entry in content.entries)
      for (var i = 0; i < entry.value.length; i++)
        ScreeningQuestion(
          number: entry.key.index * 10 + i + 1,
          domain: entry.key,
          text: entry.value[i],
          riskResponse: reverseItems[entry.key]!.contains(i + 1),
        ),
  ]);
  static const content = <ScreeningDomain, List<String>>{
    ScreeningDomain.social: [
      "Does your child make eye contact with you during play or conversation?",
      "Does your child smile back when you smile at them?",
      "Does your child respond when you call their name?",
      "Does your child point to show you something interesting, rather than just to ask for it?",
      "Does your child bring objects to you just to share enjoyment, not to ask for help?",
      "Does your child show interest in playing with other children?",
      "Does your child try to comfort you or someone else who looks upset?",
      "Does your child wave or say goodbye when someone leaves?",
      "Does your child consistently prefer to play alone rather than with others?",
      "Does your child imitate your facial expressions or gestures?",
    ],
    ScreeningDomain.speech: [
      "Does your child use single words meaningfully (for example, \"mama\" or \"ball\")?",
      "Does your child combine words into short phrases or sentences appropriate for their age?",
      "Does your child use gestures, such as pointing or waving, to communicate before or instead of words?",
      "Does your child repeat words or phrases they have heard, without an apparent purpose for the situation?",
      "Does your child respond appropriately when you ask them a simple question?",
      "Does your child use your name or a familiar word to get your attention?",
      "Does your child's tone of voice sound unusual, flat, or sing-song when speaking?",
      "Does your child ask questions to learn more about things they are curious about?",
      "Does your child take turns in a simple back-and-forth exchange, even if brief?",
      "Has your child lost words or phrases they used to say regularly?",
    ],
    ScreeningDomain.cognitive: [
      "Does your child engage in pretend or imaginative play (for example, feeding a doll or pretending to talk on a phone)?",
      "Does your child understand and follow simple one-step instructions?",
      "Does your child adjust reasonably well when a routine or plan changes unexpectedly?",
      "Does your child become extremely upset or distressed by minor changes in routine?",
      "Does your child focus on a narrow topic or object to an intense, unusual degree?",
      "Does your child understand simple cause-and-effect in play (for example, pressing a button to make a sound)?",
      "Does your child solve simple age-appropriate problems (for example, finding a hidden toy)?",
      "Does your child show curiosity by exploring new toys or environments?",
      "Does your child understand basic concepts like big/small, up/down, or in/out?",
      "Does your child get stuck on repetitive routines or rituals that are hard to interrupt?",
    ],
    ScreeningDomain.motor: [
      "Does your child display repetitive hand or finger movements, such as flapping or wiggling fingers near their eyes?",
      "Does your child walk without noticeable difficulty for their age?",
      "Does your child engage in repetitive body movements, such as rocking or spinning?",
      "Can your child climb on furniture, playground equipment, or stairs appropriately for their age?",
      "Does your child walk on their toes frequently?",
      "Does your child use both hands with similar ease for everyday tasks like drawing or eating?",
      "Does your child react unusually strongly to certain textures, sounds, or physical sensations (for example, covering ears or avoiding certain fabrics)?",
      "Can your child imitate simple physical actions you demonstrate, like clapping or waving?",
      "Does your child repeatedly line up toys or objects in a specific order?",
      "Does your child show age-appropriate coordination in activities like running, jumping, or catching?",
    ],
  };
}
