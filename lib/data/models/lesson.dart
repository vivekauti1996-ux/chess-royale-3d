class LessonStep {
  final String title;
  final String text;
  final String fen;

  /// Moves (UCI) played automatically when the learner taps "Show me".
  final List<String> demo;

  /// Accepted answers (UCI) for an interactive task. Empty + [taskAny] = any legal move.
  final List<String> task;
  final bool taskAny;
  final List<String> highlights;
  final List<String> arrows;
  const LessonStep({
    required this.title,
    required this.text,
    required this.fen,
    this.demo = const [],
    this.task = const [],
    this.taskAny = false,
    this.highlights = const [],
    this.arrows = const [],
  });
  bool get isTask => task.isNotEmpty || taskAny;
}

class Lesson {
  final String id;
  final String title;
  final String subtitle;
  final String icon; // material icon name, mapped in the UI
  final List<LessonStep> steps;
  const Lesson({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.steps,
  });
}
