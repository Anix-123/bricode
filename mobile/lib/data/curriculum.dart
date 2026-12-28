import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class SimComponent {
  SimComponent({
    required this.id,
    required this.type,
    required this.label,
    required this.pin,
    this.color,
    this.mode,
    this.cols = 16,
    this.rows = 2,
  });

  String id;
  String type;
  String label;
  Object? pin;
  String? color;
  String? mode;
  int cols;
  int rows;

  factory SimComponent.fromJson(Map<String, dynamic> json) => SimComponent(
        id: json['id'] as String,
        type: json['type'] as String,
        label: json['label'] as String,
        pin: json['pin'] as Object?,
        color: json['color'] as String?,
        mode: json['mode'] as String?,
        cols: (json['cols'] as num?)?.toInt() ?? 16,
        rows: (json['rows'] as num?)?.toInt() ?? 2,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'label': label,
        'pin': pin,
        if (color != null) 'color': color,
        if (mode != null) 'mode': mode,
        'cols': cols,
        'rows': rows,
      };

  SimComponent copy() => SimComponent(
        id: id,
        type: type,
        label: label,
        pin: pin,
        color: color,
        mode: mode,
        cols: cols,
        rows: rows,
      );
}

/// Extrémité d'un fil : une borne de la carte ou une borne d'un composant.
class WireEnd {
  const WireEnd.board(this.pin) : part = null, terminal = null;
  const WireEnd.part(this.part, this.terminal) : pin = null;

  final String? pin;
  final String? part;
  final String? terminal;

  bool get isBoard => pin != null;

  String get key => isBoard ? 'board:$pin' : 'part:$part:$terminal';

  factory WireEnd.fromJson(Map<String, dynamic> json) {
    if (json['kind'] == 'board') return WireEnd.board(json['pin'] as String);
    return WireEnd.part(json['part'] as String, json['terminal'] as String);
  }

  Map<String, dynamic> toJson() =>
      isBoard ? {'kind': 'board', 'pin': pin} : {'kind': 'part', 'part': part, 'terminal': terminal};

  @override
  bool operator ==(Object other) => other is WireEnd && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

class Wire {
  const Wire({required this.id, required this.from, required this.to});

  final String id;
  final WireEnd from;
  final WireEnd to;

  factory Wire.fromJson(Map<String, dynamic> json) => Wire(
        id: json['id'] as String,
        from: WireEnd.fromJson(json['from'] as Map<String, dynamic>),
        to: WireEnd.fromJson(json['to'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() => {'id': id, 'from': from.toJson(), 'to': to.toJson()};
}

class Preset {
  final String id;
  final String label;
  final String description;
  final List<SimComponent> components;

  /// Fils du montage. Absent : le câblage est déduit des broches (pin) de chaque composant.
  final List<Wire>? wires;

  const Preset({required this.id, required this.label, required this.description, required this.components, this.wires});

  factory Preset.fromJson(Map<String, dynamic> json) => Preset(
        id: json['id'] as String,
        label: json['label'] as String,
        description: json['description'] as String,
        components: (json['components'] as List<dynamic>)
            .map((item) => SimComponent.fromJson(item as Map<String, dynamic>))
            .toList(),
      );
}

class LessonBlock {
  final String type;
  final String? text;
  final List<String> items;
  final String? tone;
  final String? title;
  final String? code;
  final String? caption;

  const LessonBlock({
    required this.type,
    this.text,
    this.items = const [],
    this.tone,
    this.title,
    this.code,
    this.caption,
  });

  factory LessonBlock.fromJson(Map<String, dynamic> json) => LessonBlock(
        type: json['type'] as String,
        text: json['text'] as String?,
        items: (json['items'] as List<dynamic>?)?.map((item) => item as String).toList() ?? const [],
        tone: json['tone'] as String?,
        title: json['title'] as String?,
        code: json['code'] as String?,
        caption: json['caption'] as String?,
      );
}

class QuizQuestion {
  final String question;
  final List<String> options;
  final int answer;
  final String explanation;

  const QuizQuestion({
    required this.question,
    required this.options,
    required this.answer,
    required this.explanation,
  });

  factory QuizQuestion.fromJson(Map<String, dynamic> json) => QuizQuestion(
        question: json['question'] as String,
        options: (json['options'] as List<dynamic>).map((item) => item as String).toList(),
        answer: (json['answer'] as num).toInt(),
        explanation: json['explanation'] as String,
      );
}

class Challenge {
  final String title;
  final String brief;
  final String hint;

  const Challenge({required this.title, required this.brief, required this.hint});

  factory Challenge.fromJson(Map<String, dynamic> json) => Challenge(
        title: json['title'] as String,
        brief: json['brief'] as String,
        hint: json['hint'] as String,
      );
}

class Lesson {
  final String slug;
  final int number;
  final String title;
  final String summary;
  final int duration;
  final List<String> objectives;
  final String preset;
  final List<LessonBlock> blocks;
  final String solutionCode;
  final String starterCode;
  final Challenge challenge;
  final List<QuizQuestion> quiz;

  const Lesson({
    required this.slug,
    required this.number,
    required this.title,
    required this.summary,
    required this.duration,
    required this.objectives,
    required this.preset,
    required this.blocks,
    required this.solutionCode,
    required this.starterCode,
    required this.challenge,
    required this.quiz,
  });

  factory Lesson.fromJson(Map<String, dynamic> json) => Lesson(
        slug: json['slug'] as String,
        number: (json['number'] as num).toInt(),
        title: json['title'] as String,
        summary: json['summary'] as String,
        duration: (json['duration'] as num).toInt(),
        objectives: (json['objectives'] as List<dynamic>).map((item) => item as String).toList(),
        preset: json['preset'] as String,
        blocks: (json['blocks'] as List<dynamic>)
            .map((item) => LessonBlock.fromJson(item as Map<String, dynamic>))
            .toList(),
        solutionCode: json['solutionCode'] as String,
        starterCode: json['starterCode'] as String,
        challenge: Challenge.fromJson(json['challenge'] as Map<String, dynamic>),
        quiz: (json['quiz'] as List<dynamic>)
            .map((item) => QuizQuestion.fromJson(item as Map<String, dynamic>))
            .toList(),
      );
}

class Module {
  final String id;
  final int number;
  final String title;
  final String description;
  final String accent;
  final List<String> lessonSlugs;

  const Module({
    required this.id,
    required this.number,
    required this.title,
    required this.description,
    required this.accent,
    required this.lessonSlugs,
  });

  factory Module.fromJson(Map<String, dynamic> json) => Module(
        id: json['id'] as String,
        number: (json['number'] as num).toInt(),
        title: json['title'] as String,
        description: json['description'] as String,
        accent: json['accent'] as String,
        lessonSlugs: (json['lessonSlugs'] as List<dynamic>).map((item) => item as String).toList(),
      );
}

class Curriculum {
  final String title;
  final List<Module> modules;
  final List<Lesson> lessons;
  final List<Preset> presets;

  Curriculum({required this.title, required this.modules, required this.lessons, required this.presets});

  late final Map<String, Lesson> _lessonsBySlug = {for (final lesson in lessons) lesson.slug: lesson};
  late final Map<String, Preset> _presetsById = {for (final preset in presets) preset.id: preset};

  factory Curriculum.fromJson(Map<String, dynamic> json) => Curriculum(
        title: json['title'] as String,
        modules: (json['modules'] as List<dynamic>)
            .map((item) => Module.fromJson(item as Map<String, dynamic>))
            .toList(),
        lessons: (json['lessons'] as List<dynamic>)
            .map((item) => Lesson.fromJson(item as Map<String, dynamic>))
            .toList(),
        presets: (json['presets'] as List<dynamic>)
            .map((item) => Preset.fromJson(item as Map<String, dynamic>))
            .toList(),
      );

  static Future<Curriculum> load() async {
    final raw = await rootBundle.loadString('assets/curriculum.json');
    return Curriculum.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Lesson? lesson(String slug) => _lessonsBySlug[slug];

  Preset preset(String id) => _presetsById[id] ?? presets.first;

  Module moduleFor(String slug) => modules.firstWhere(
        (module) => module.lessonSlugs.contains(slug),
        orElse: () => modules.first,
      );

  Preset presetForLesson(Lesson lesson) => preset(lesson.preset);

  Lesson nextFor(Set<String> completed) {
    for (final lesson in lessons) {
      if (!completed.contains(lesson.slug)) return lesson;
    }
    return lessons.last;
  }

  Lesson? nextLessonAfter(String slug) {
    final index = lessons.indexWhere((lesson) => lesson.slug == slug);
    if (index < 0 || index >= lessons.length - 1) return null;
    return lessons[index + 1];
  }

  Lesson? previousLessonBefore(String slug) {
    final index = lessons.indexWhere((lesson) => lesson.slug == slug);
    if (index <= 0) return null;
    return lessons[index - 1];
  }

  int get totalDuration => lessons.fold(0, (sum, lesson) => sum + lesson.duration);
}
