import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/curriculum.dart';
import '../engine/components.dart';

const String defaultLabCode = '''// Labo : câble ton montage, puis écris ton programme ici.
// Exemple : la LED intégrée clignote, même sans aucun fil.
void setup() {
  pinMode(LED_BUILTIN, OUTPUT);
}

void loop() {
  digitalWrite(LED_BUILTIN, HIGH);
  delay(500);
  digitalWrite(LED_BUILTIN, LOW);
  delay(500);
}
''';

/// Contenu du labo : composants, fils et code, conservés sur le téléphone.
class LabContent {
  const LabContent({required this.components, required this.wires, required this.code});

  final List<SimComponent> components;
  final List<Wire> wires;
  final String code;
}

class Draft {
  const Draft({required this.presetId, required this.code, required this.source, required this.lessonSlug});

  final String presetId;
  final String code;
  final String source;
  final String lessonSlug;

  Draft copyWith({String? presetId, String? code, String? source, String? lessonSlug}) => Draft(
        presetId: presetId ?? this.presetId,
        code: code ?? this.code,
        source: source ?? this.source,
        lessonSlug: lessonSlug ?? this.lessonSlug,
      );

  Map<String, dynamic> toJson() => {
        'presetId': presetId,
        'code': code,
        'source': source,
        'lessonSlug': lessonSlug,
      };
}

class WorkshopRequest {
  const WorkshopRequest({
    required this.presetId,
    required this.code,
    required this.source,
    required this.lessonSlug,
  });

  final String presetId;
  final String code;
  final String source;
  final String lessonSlug;
}

class AppState extends ChangeNotifier {
  AppState(this.curriculum);

  static const String progressKey = 'bricode.progress.v1';
  static const String draftKey = 'bricode.atelier.v1';
  static const String labKey = 'bricode.labo.v1';

  final Curriculum curriculum;

  SharedPreferences? _prefs;
  final Set<String> _completed = {};
  final Map<String, int> _quizScores = {};
  String? _lastLesson;

  Draft? savedDraft;
  WorkshopRequest? workshopRequest;
  int tabIndex = 0;

  Set<String> get completed => Set.unmodifiable(_completed);
  Map<String, int> get quizScores => Map.unmodifiable(_quizScores);
  String? get lastLesson => _lastLesson;
  int get completedCount => _completed.length;
  int get totalLessons => curriculum.lessons.length;
  int get percent => totalLessons == 0 ? 0 : ((completedCount / totalLessons) * 100).round();

  Lesson get nextLesson => curriculum.nextFor(_completed);

  bool isCompleted(String slug) => _completed.contains(slug);

  int? quizScore(String slug) => _quizScores[slug];

  Lesson lessonForPreset(String presetId) =>
      curriculum.lessons.where((lesson) => lesson.preset == presetId).firstOrNull ?? curriculum.lessons.first;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _loadProgress(_prefs!.getString(progressKey));
    savedDraft = _sanitizeDraft(_prefs!.getString(draftKey));
    notifyListeners();
  }

  void _loadProgress(String? raw) {
    _completed.clear();
    _quizScores.clear();
    _lastLesson = null;
    if (raw == null) return;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return;
      final validSlugs = {for (final lesson in curriculum.lessons) lesson.slug};
      final completedRaw = data['completed'];
      if (completedRaw is List) {
        for (final slug in completedRaw) {
          if (slug is String && validSlugs.contains(slug)) _completed.add(slug);
        }
      }
      final scoresRaw = data['quizScores'];
      if (scoresRaw is Map) {
        scoresRaw.forEach((key, value) {
          if (key is String && validSlugs.contains(key) && value is num) {
            _quizScores[key] = value.round();
          }
        });
      }
      final last = data['lastLesson'];
      if (last is String && validSlugs.contains(last)) _lastLesson = last;
    } catch (_) {
      // Données illisibles : on repart d'une progression vide.
    }
  }

  Draft? _sanitizeDraft(String? raw) {
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return null;
      final presetId = data['presetId'];
      final code = data['code'];
      if (presetId is! String || !curriculum.presets.any((preset) => preset.id == presetId)) return null;
      if (code is! String) return null;
      final lesson = lessonForPreset(presetId);
      final rawSource = data['source'];
      final source = rawSource == 'starter' || rawSource == 'solution' || rawSource == 'custom' ? rawSource as String : 'custom';
      final slugRaw = data['lessonSlug'];
      final lessonSlug = slugRaw is String && curriculum.lesson(slugRaw) != null ? slugRaw : lesson.slug;
      return Draft(presetId: presetId, code: code, source: source, lessonSlug: lessonSlug);
    } catch (_) {
      return null;
    }
  }

  Draft defaultDraft() {
    final lesson = curriculum.lesson('faire-clignoter-la-led') ?? curriculum.lessons.first;
    return Draft(presetId: lesson.preset, code: lesson.solutionCode, source: 'solution', lessonSlug: lesson.slug);
  }

  Future<void> _saveProgress() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      await prefs.setString(
        progressKey,
        jsonEncode({
          'completed': _completed.toList(),
          'quizScores': _quizScores,
          'lastLesson': _lastLesson,
        }),
      );
    } catch (_) {
      // Le stockage local peut être indisponible : la progression reste en mémoire.
    }
  }

  Future<void> completeLesson(String slug, int percentage) async {
    _completed.add(slug);
    final previous = _quizScores[slug] ?? 0;
    _quizScores[slug] = percentage > previous ? percentage : previous;
    _lastLesson = slug;
    notifyListeners();
    await _saveProgress();
  }

  Future<void> visitLesson(String slug) async {
    if (_lastLesson == slug) return;
    _lastLesson = slug;
    notifyListeners();
    await _saveProgress();
  }

  Future<void> resetProgress() async {
    _completed.clear();
    _quizScores.clear();
    _lastLesson = null;
    notifyListeners();
    await _saveProgress();
  }

  void openWorkshop(WorkshopRequest request) {
    workshopRequest = request;
    notifyListeners();
  }

  void consumeWorkshop() {
    workshopRequest = null;
  }

  void goToTab(int index) {
    if (tabIndex == index) return;
    tabIndex = index;
    notifyListeners();
  }

  LabContent loadLab() {
    final raw = _prefs?.getString(labKey);
    final empty = LabContent(components: [], wires: [], code: defaultLabCode);
    if (raw == null) return empty;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return empty;
      final components = <SimComponent>[];
      final rawComponents = data['components'];
      if (rawComponents is List) {
        for (final item in rawComponents) {
          if (item is! Map<String, dynamic>) continue;
          final id = item['id'];
          final type = item['type'];
          if (id is! String || type is! String || !isKnownComponentType(type)) continue;
          if (components.any((component) => component.id == id)) continue;
          final base = createComponent(type, id);
          final label = item['label'];
          final color = item['color'];
          final cols = item['cols'];
          final rows = item['rows'];
          components.add(SimComponent(
            id: id,
            type: type,
            label: label is String ? label : base.label,
            pin: '',
            color: color == 'red' || color == 'yellow' || color == 'green' || color == 'amber' ? color as String : base.color,
            mode: base.mode,
            cols: cols is num ? cols.toInt() : base.cols,
            rows: rows is num ? rows.toInt() : base.rows,
          ));
        }
      }
      final partTerminals = {
        for (final component in components)
          component.id: {for (final terminal in terminalsOf(component.type)) terminal.id},
      };
      WireEnd? parseEnd(Object? raw) {
        if (raw is! Map<String, dynamic>) return null;
        if (raw['kind'] == 'board') {
          final pin = raw['pin'];
          if (pin is String && boardTerminalIds.contains(pin)) return WireEnd.board(pin);
          return null;
        }
        if (raw['kind'] == 'part') {
          final part = raw['part'];
          final terminal = raw['terminal'];
          if (part is String && terminal is String && (partTerminals[part]?.contains(terminal) ?? false)) {
            return WireEnd.part(part, terminal);
          }
        }
        return null;
      }

      final wires = <Wire>[];
      final rawWires = data['wires'];
      if (rawWires is List) {
        for (final item in rawWires) {
          if (item is! Map<String, dynamic>) continue;
          final id = item['id'];
          final from = parseEnd(item['from']);
          final to = parseEnd(item['to']);
          if (id is! String || from == null || to == null) continue;
          if (wires.any((wire) => wire.id == id)) continue;
          wires.add(Wire(id: id, from: from, to: to));
        }
      }
      final rawCode = data['code'];
      return LabContent(components: components, wires: wires, code: rawCode is String ? rawCode : defaultLabCode);
    } catch (_) {
      return empty;
    }
  }

  Future<void> saveLab(LabContent lab) async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      await prefs.setString(
        labKey,
        jsonEncode({
          'code': lab.code,
          'components': lab.components.map((component) => component.toJson()).toList(),
          'wires': lab.wires.map((wire) => wire.toJson()).toList(),
        }),
      );
    } catch (_) {
      // Stockage local indisponible : le labo reste en mémoire.
    }
  }

  Future<void> saveDraft(Draft draft) async {
    savedDraft = draft;
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      await prefs.setString(draftKey, jsonEncode(draft.toJson()));
    } catch (_) {
      // Stockage local indisponible : le brouillon reste en mémoire.
    }
  }
}
