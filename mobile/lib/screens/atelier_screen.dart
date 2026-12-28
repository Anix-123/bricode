import 'package:material_ui/material_ui.dart';

import '../data/curriculum.dart';
import '../engine/errors.dart';
import '../engine/interpreter.dart';
import '../engine/parser.dart';
import '../engine/virtual_board.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/code_editor.dart';
import '../widgets/logo.dart';
import '../widgets/simulator.dart';

class AtelierScreen extends StatefulWidget {
  const AtelierScreen({super.key, required this.state});

  final AppState state;

  @override
  State<AtelierScreen> createState() => _AtelierScreenState();
}

class _AtelierScreenState extends State<AtelierScreen> {
  late VirtualBoard _board;
  late ArduinoEditingController _controller;
  late String _presetId;
  late String _lessonSlug;
  late String _source;
  Interpreter? _interpreter;
  String _mode = 'lesson';
  int _lastSavedRevision = 0;

  bool get _labMode => _mode == 'lab';
  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    final request = state.workshopRequest;
    Draft initial;
    if (request != null) {
      state.consumeWorkshop();
      initial = Draft(
        presetId: request.presetId,
        code: request.code,
        source: request.source,
        lessonSlug: request.lessonSlug,
      );
    } else {
      initial = state.savedDraft ?? state.defaultDraft();
    }
    final lesson = state.curriculum.lesson(initial.lessonSlug) ?? state.lessonForPreset(initial.presetId);
    final presetKnown = state.curriculum.presets.any((preset) => preset.id == initial.presetId);
    _presetId = presetKnown ? initial.presetId : lesson.preset;
    _lessonSlug = lesson.slug;
    _source = initial.source;
    _controller = ArduinoEditingController(text: initial.code);
    _board = VirtualBoard(state.curriculum.preset(_presetId));
    _board.addListener(_handleBoardChanged);
    state.addListener(_handleStateChange);
  }

  @override
  void dispose() {
    state.removeListener(_handleStateChange);
    _interpreter?.stop();
    _interpreter = null;
    _board.removeListener(_handleBoardChanged);
    _board.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Une leçon peut demander d'ouvrir l'atelier avec son code et son montage.
  void _handleStateChange() {
    final request = state.workshopRequest;
    if (request == null || !mounted) return;
    state.consumeWorkshop();
    _applyDraft(Draft(
      presetId: request.presetId,
      code: request.code,
      source: request.source,
      lessonSlug: request.lessonSlug,
    ));
  }

  void _stopCurrent({bool clearError = true}) {
    final interpreter = _interpreter;
    _interpreter = null;
    interpreter?.stop();
    if (_board.running) _board.stopRun(clearError ? null : _board.error);
  }

  void _applyDraft(Draft next) {
    final wasLab = _labMode;
    if (wasLab) _persistLab();
    _mode = 'lesson';
    final oldBoard = _board;
    _stopCurrent();
    if (next.presetId != _presetId || wasLab) {
      final board = VirtualBoard(state.curriculum.preset(next.presetId));
      oldBoard.removeListener(_handleBoardChanged);
      board.addListener(_handleBoardChanged);
      _board = board;
      // L'ancien panneau se retire au prochain frame : on libère la carte juste après.
      WidgetsBinding.instance.addPostFrameCallback((_) => oldBoard.dispose());
    } else {
      oldBoard.stopRun(null);
    }
    _presetId = next.presetId;
    _lessonSlug = next.lessonSlug;
    _source = next.source;
    _controller.value = TextEditingValue(text: next.code, selection: TextSelection.collapsed(offset: next.code.length));
    state.saveDraft(next);
    if (mounted) setState(() {});
  }

  void _selectPreset(String? presetId) {
    if (presetId == null || presetId == _presetId) return;
    final lesson = state.lessonForPreset(presetId);
    _applyDraft(Draft(presetId: lesson.preset, code: lesson.solutionCode, source: 'solution', lessonSlug: lesson.slug));
  }

  void _loadSource(String source) {
    final lesson = state.curriculum.lesson(_lessonSlug) ?? state.lessonForPreset(_presetId);
    _applyDraft(Draft(
      presetId: _presetId,
      code: source == 'solution' ? lesson.solutionCode : lesson.starterCode,
      source: source,
      lessonSlug: lesson.slug,
    ));
  }

  void _onCodeChanged(String value) {
    if (_labMode) {
      _persistLab(code: value);
      return;
    }
    final next = Draft(presetId: _presetId, code: value, source: 'custom', lessonSlug: _lessonSlug);
    state.saveDraft(next);
    if (_source != 'custom') {
      setState(() => _source = 'custom');
    }
  }

  /// Sauvegarde le labo (composants, fils et code) sur le téléphone.
  void _persistLab({String? code}) {
    if (!_labMode) return;
    state.saveLab(LabContent(
      code: code ?? _controller.text,
      components: _board.components.map((component) => component.copy()).toList(),
      wires: List<Wire>.of(_board.wires),
    ));
  }

  void _handleBoardChanged() {
    if (!_labMode) return;
    if (_board.revision == _lastSavedRevision) return;
    _lastSavedRevision = _board.revision;
    _persistLab();
  }

  void _switchBoard(VirtualBoard next) {
    final oldBoard = _board;
    oldBoard.removeListener(_handleBoardChanged);
    next.addListener(_handleBoardChanged);
    _board = next;
    WidgetsBinding.instance.addPostFrameCallback((_) => oldBoard.dispose());
  }

  void _openLab() {
    if (_labMode) return;
    _stopCurrent();
    final saved = state.loadLab();
    final board = VirtualBoard(Preset(
      id: 'lab',
      label: 'Labo',
      description: 'Montage libre : à toi de choisir les composants et de les relier.',
      components: saved.components,
      wires: saved.wires,
    ));
    _switchBoard(board);
    _lastSavedRevision = board.revision;
    _mode = 'lab';
    _controller.value = TextEditingValue(text: saved.code, selection: TextSelection.collapsed(offset: saved.code.length));
    if (mounted) setState(() {});
  }

  void _openLessons() {
    if (!_labMode) return;
    _persistLab();
    _stopCurrent();
    _switchBoard(VirtualBoard(state.curriculum.preset(_presetId)));
    _mode = 'lesson';
    final draft = state.savedDraft ?? state.defaultDraft();
    _controller.value = TextEditingValue(text: draft.code, selection: TextSelection.collapsed(offset: draft.code.length));
    if (mounted) setState(() {});
  }

  void _run() {
    _stopCurrent();
    final board = _board;
    board.prepareRun();
    Program program;
    try {
      program = parseProgram(_controller.text);
    } catch (error) {
      board.stopRun(formatArduinoError(error));
      return;
    }
    final interpreter = Interpreter(program, board);
    _interpreter = interpreter;
    interpreter.run().then((_) {
      if (identical(_interpreter, interpreter)) _interpreter = null;
    });
  }

  void _stop() {
    _stopCurrent();
  }

  void _reset() {
    _stopCurrent();
    _board.prepareRun();
    _board.stopRun(null);
  }

  @override
  Widget build(BuildContext context) {
    final curriculum = state.curriculum;
    final preset = curriculum.preset(_presetId);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1220),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      BricodeLogo(compact: true, onTap: () => state.goToTab(0)),
                      const Spacer(),
                      const PillTag(
                        label: 'Fonctionne sans connexion',
                        icon: Icons.wifi_off_rounded,
                        background: AppColors.tealSoft,
                        foreground: AppColors.tealInk,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const EyebrowText('Atelier', color: AppColors.orangeInk),
                  const SizedBox(height: 6),
                  Text('Écris. Simule. Recommence.', style: kDisplay.copyWith(fontSize: 30)),
                  const SizedBox(height: 8),
                  Text(
                    'Un éditeur et un simulateur dans le même écran. Choisis un montage, modifie le code, puis appuie sur Exécuter.',
                    style: kBody.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 16),
                  _buildToolbar(curriculum, preset),
                  const SizedBox(height: 14),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 11, child: _buildEditor()),
                        const SizedBox(width: 18),
                        Expanded(flex: 9, child: SimulatorPanel(board: _board, labMode: _labMode)),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildEditor(),
                        const SizedBox(height: 16),
                        SimulatorPanel(board: _board, labMode: _labMode),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildToolbar(Curriculum curriculum, Preset preset) {
    return PaperCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildModeSwitch(),
          const SizedBox(height: 10),
          if (!_labMode)
            Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('montage-$_presetId'),
                  initialValue: _presetId,
                  isExpanded: true,
                  icon: const Icon(Icons.expand_more_rounded),
                  dropdownColor: AppColors.card,
                  borderRadius: BorderRadius.circular(16),
                  style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w600, fontSize: 14, color: AppColors.ink),
                  decoration: InputDecoration(
                    labelText: 'Montage',
                    labelStyle: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.muted),
                    filled: true,
                    fillColor: AppColors.paper,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.orange, width: 1.6)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line)),
                  ),
                  items: [
                    for (final lesson in curriculum.lessons)
                      DropdownMenuItem<String>(
                        value: lesson.preset,
                        child: Text(
                          '${lesson.number.toString().padLeft(2, '0')} · ${lesson.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _selectPreset,
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                onPressed: _reset,
                tooltip: 'Réinitialiser le simulateur',
                icon: const Icon(Icons.restart_alt_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.paper,
                  side: const BorderSide(color: AppColors.line),
                  minimumSize: const Size(48, 48),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _labMode
                ? 'Labo : ajoute des composants, relie les fils à la main, puis teste ton programme. Tout reste dans ton téléphone.'
                : preset.description,
            style: kBody.copyWith(fontSize: 13.5, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: _board,
            builder: (context, _) {
              final running = _board.running;
              return Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _run,
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: const Text('Exécuter'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: running ? _stop : null,
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('Arrêter'),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildModeSwitch() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: AppColors.paper2, borderRadius: BorderRadius.circular(12)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _modeButton('Montages', Icons.menu_book_rounded, !_labMode, _openLessons),
            _modeButton('Labo', Icons.science_rounded, _labMode, _openLab),
          ],
        ),
      ),
    );
  }

  Widget _modeButton(String label, IconData icon, bool active, VoidCallback onTap) {
    return Material(
      color: active ? AppColors.card : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: active ? AppColors.orangeInk : AppColors.muted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'DMSans',
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  color: active ? AppColors.ink : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditor() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        color: AppColors.codeBg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              decoration: const BoxDecoration(
                color: Color(0xFF0D1512),
                border: Border(bottom: BorderSide(color: Color(0xFF22302B))),
              ),
              child: Row(
                children: [
                  _dot(AppColors.orange),
                  const SizedBox(width: 6),
                  _dot(AppColors.yellow),
                  const SizedBox(width: 6),
                  _dot(AppColors.teal),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _labMode ? 'labo.ino' : 'croquis.ino',
                      overflow: TextOverflow.ellipsis,
                      style: kMono.copyWith(fontSize: 12.5, color: const Color(0xFF9BA9A2)),
                    ),
                  ),
                  const Icon(Icons.cloud_done_outlined, size: 14, color: Color(0xFF7E9389)),
                  const SizedBox(width: 4),
                  const Text('Sauvegardé', style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w500, fontSize: 11.5, color: Color(0xFF7E9389))),
                  const SizedBox(width: 8),
                  if (_labMode)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                      decoration: BoxDecoration(color: const Color(0xFF1B2824), borderRadius: BorderRadius.circular(10)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.science_rounded, size: 13, color: Color(0xFFFFB38F)),
                          SizedBox(width: 5),
                          Text('Labo', style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 11.5, color: Color(0xFFFFB38F))),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(color: const Color(0xFF1B2824), borderRadius: BorderRadius.circular(10)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _sourceButton('Départ', 'starter'),
                          _sourceButton('Solution', 'solution'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            CodeEditor(
              controller: _controller,
              onChanged: _onCodeChanged,
              height: 300,
            ),
            ListenableBuilder(
              listenable: _board,
              builder: (context, _) {
                final error = _board.error;
                if (error != null) {
                  return Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    decoration: const BoxDecoration(
                      color: Color(0xFF3B1D19),
                      border: Border(top: BorderSide(color: Color(0xFF6A342B))),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFFFB38F)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            error,
                            style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w500, fontSize: 13, height: 1.4, color: Color(0xFFFFD9CC)),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: const BoxDecoration(
                    color: Color(0xFF0D1512),
                    border: Border(top: BorderSide(color: Color(0xFF22302B))),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.tips_and_updates_outlined, size: 15, color: Color(0xFF9BA9A2)),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'Appuie sur Exécuter pour lancer le simulateur.',
                          style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w500, fontSize: 12, color: Color(0xFF9BA9A2)),
                        ),
                      ),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _controller,
                        builder: (context, value, _) {
                          final lines = value.text.split('\n').length;
                          return Text(
                            '$lines ligne${lines > 1 ? 's' : ''}',
                            style: kMono.copyWith(fontSize: 11, color: const Color(0xFF9BA9A2)),
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color color) => Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle));

  Widget _sourceButton(String label, String source) {
    final active = _source == source;
    return Material(
      color: active ? AppColors.orange : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: () => _loadSource(source),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'DMSans',
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              color: active ? AppColors.ink : const Color(0xFFB9C7C0),
            ),
          ),
        ),
      ),
    );
  }
}
