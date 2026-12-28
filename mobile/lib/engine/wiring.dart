import '../data/curriculum.dart';
import 'components.dart';
import 'pins.dart';

/// Réseau électrique : bornes reliées par les fils, les résistances (toujours passantes)
/// et les boutons listés dans [closedParts] (appuyés).
class NetAnalysis {
  NetAnalysis(this._parent, this._connectedKeys, this._pinsByRoot);

  final Map<String, String> _parent;
  final Set<String> _connectedKeys;
  final Map<String, List<String>> _pinsByRoot;

  String _find(String start) {
    var root = start;
    while ((_parent[root] ?? root) != root) {
      root = _parent[root]!;
    }
    var current = start;
    while (current != root) {
      final next = _parent[current] ?? current;
      _parent[current] = root;
      current = next;
    }
    return root;
  }

  /// Deux bornes sont-elles reliées par un fil, une résistance ou un bouton appuyé ?
  bool same(WireEnd a, WireEnd b) => _find(a.key) == _find(b.key);

  /// Bornes de la carte présentes dans le même réseau électrique.
  List<String> pins(WireEnd end) => _pinsByRoot[_find(end.key)] ?? const [];

  /// Une borne est-elle reliée à au moins une autre borne ?
  bool connected(WireEnd end) => _connectedKeys.contains(end.key);
}

NetAnalysis analyzeWiring(List<SimComponent> components, List<Wire> wires, [Iterable<String> closedParts = const []]) {
  final parent = <String, String>{};

  String find(String start) {
    var root = start;
    while ((parent[root] ?? root) != root) {
      root = parent[root]!;
    }
    var current = start;
    while (current != root) {
      final next = parent[current] ?? current;
      parent[current] = root;
      current = next;
    }
    return root;
  }

  void union(String a, String b) {
    final ra = find(a);
    final rb = find(b);
    if (ra != rb) parent[ra] = rb;
  }

  final connectedKeys = <String>{};
  for (final wire in wires) {
    final a = wire.from.key;
    final b = wire.to.key;
    connectedKeys.add(a);
    connectedKeys.add(b);
    union(a, b);
  }
  for (final component in components) {
    if (component.type == 'resistor') {
      final a = WireEnd.part(component.id, 'a').key;
      final b = WireEnd.part(component.id, 'b').key;
      connectedKeys.add(a);
      connectedKeys.add(b);
      union(a, b);
    }
  }
  for (final id in closedParts) {
    final component = components.where((item) => item.id == id && item.type == 'button').firstOrNull;
    if (component == null) continue;
    union(WireEnd.part(id, 'a').key, WireEnd.part(id, 'b').key);
  }

  final pinsByRoot = <String, List<String>>{};
  for (final pin in boardTerminalIds) {
    final root = find('board:$pin');
    pinsByRoot.putIfAbsent(root, () => []).add(pin);
  }
  return NetAnalysis(parent, connectedKeys, pinsByRoot);
}

/// Niveau lumineux (0 à 255) d'une LED d'après ses fils et les sorties des broches.
int ledLevel(NetAnalysis net, SimComponent component, Map<int, int> outputs) {
  final anode = WireEnd.part(component.id, 'anode');
  final cathode = WireEnd.part(component.id, 'cathode');
  const gnd = WireEnd.board('GND');
  if (net.same(anode, cathode) || net.same(anode, gnd)) return 0;
  if (!net.same(cathode, gnd)) return 0;
  var level = 0;
  for (final pin in net.pins(anode)) {
    if (pin == 'GND') return 0;
    if (pin == '5V') {
      if (level < 255) level = 255;
    } else if (pin == '3V3') {
      if (level < 170) level = 170;
    } else {
      final number = normalizePin(pin);
      final value = outputs[number];
      if (number >= 0 && value != null && value > level) level = value;
    }
  }
  return level.clamp(0, 255);
}

/// Effet d'un bouton appuyé sur une broche : tirée vers GND (« low ») ou vers 5V (« high »).
String? buttonSense(NetAnalysis net, String pinTerminal, List<SimComponent> components, bool Function(String id) isPressed) {
  final pin = WireEnd.board(pinTerminal);
  const gnd = WireEnd.board('GND');
  const vcc = WireEnd.board('5V');
  for (final component in components) {
    if (component.type != 'button' || !isPressed(component.id)) continue;
    final a = WireEnd.part(component.id, 'a');
    final b = WireEnd.part(component.id, 'b');
    for (final legs in [[a, b], [b, a]]) {
      final atPin = legs[0];
      final other = legs[1];
      if (!net.same(pin, atPin)) continue;
      if (net.same(other, gnd)) return 'low';
      if (net.same(other, vcc)) return 'high';
    }
  }
  return null;
}

/// Vérifie qu'un écran LCD est relié en I2C : SDA sur A4 et SCL sur A5.
bool lcdWired(NetAnalysis net, SimComponent component) {
  return net.same(WireEnd.part(component.id, 'sda'), const WireEnd.board('A4')) &&
      net.same(WireEnd.part(component.id, 'scl'), const WireEnd.board('A5'));
}

const Set<String> _analogPins = {'A0', 'A1', 'A2', 'A3', 'A4', 'A5'};

bool _isSignalPin(String pin) => pin != 'GND' && pin != '5V' && pin != '3V3' && normalizePin(pin) >= 0;

/// Liste courte en français des branchements manquants ou suspects.
List<String> diagnoseWiring(List<SimComponent> components, List<Wire> wires) {
  if (components.isEmpty) return [];
  final net = analyzeWiring(components, wires);
  final messages = <String>[];
  const gnd = WireEnd.board('GND');
  const vcc = WireEnd.board('5V');

  for (final c in components) {
    final label = c.label;
    switch (c.type) {
      case 'led':
        final anode = WireEnd.part(c.id, 'anode');
        final cathode = WireEnd.part(c.id, 'cathode');
        final anodePins = net.pins(anode);
        final hasDrive = anodePins.any((pin) => pin == '5V' || pin == '3V3' || (pin != 'GND' && normalizePin(pin) >= 0));
        if (net.same(anode, gnd)) {
          messages.add('$label : la borne + est reliée à GND, elle ne peut pas s’allumer.');
        } else if (!hasDrive) {
          messages.add('$label : relie la borne + à une broche.');
        }
        if (!net.same(cathode, gnd)) messages.add('$label : relie la borne − à GND.');
        break;
      case 'resistor':
        final a = WireEnd.part(c.id, 'a');
        final b = WireEnd.part(c.id, 'b');
        if (!net.connected(a) && !net.connected(b)) {
          messages.add('$label : place ses deux pattes dans le circuit.');
        } else if (!net.connected(a) || !net.connected(b)) {
          messages.add('$label : une patte n’est reliée à rien.');
        }
        break;
      case 'button':
        final a = WireEnd.part(c.id, 'a');
        final b = WireEnd.part(c.id, 'b');
        if (!net.connected(a) && !net.connected(b)) {
          messages.add('$label : relie une patte à une broche et l’autre à GND.');
        } else {
          final aPins = net.pins(a);
          final bPins = net.pins(b);
          final onSignal = aPins.any(_isSignalPin) || bPins.any(_isSignalPin);
          final toGnd = net.same(a, gnd) || net.same(b, gnd);
          final toVcc = net.same(a, vcc) || net.same(b, vcc);
          if (!onSignal) messages.add('$label : aucune patte n’est reliée à une broche.');
          if (!toGnd && !toVcc) messages.add('$label : relie une patte à GND.');
          if (net.same(a, b)) messages.add('$label : ses deux pattes sont reliées ensemble, il ne fait rien.');
        }
        break;
      case 'potentiometer':
      case 'light':
        final sigPins = net.pins(WireEnd.part(c.id, 'sig'));
        if (!sigPins.any(_analogPins.contains)) {
          messages.add('$label : relie la borne SIG à une entrée analogique (A0 à A5).');
        }
        if (!net.same(WireEnd.part(c.id, 'vcc'), vcc)) messages.add('$label : relie VCC à 5V.');
        if (!net.same(WireEnd.part(c.id, 'gnd'), gnd)) messages.add('$label : relie GND à GND.');
        break;
      case 'buzzer':
        final plusPins = net.pins(WireEnd.part(c.id, 'plus'));
        if (!plusPins.any(_isSignalPin)) messages.add('$label : relie la borne + à une broche numérique.');
        if (!net.same(WireEnd.part(c.id, 'minus'), gnd)) messages.add('$label : relie la borne − à GND.');
        break;
      case 'servo':
        final sigPins = net.pins(WireEnd.part(c.id, 'sig'));
        if (!sigPins.any(_isSignalPin)) messages.add('$label : relie SIG à une broche (PWM de préférence).');
        if (!net.same(WireEnd.part(c.id, 'vcc'), vcc)) messages.add('$label : relie VCC à 5V.');
        if (!net.same(WireEnd.part(c.id, 'gnd'), gnd)) messages.add('$label : relie GND à GND.');
        break;
      case 'lcd':
        if (!net.same(WireEnd.part(c.id, 'sda'), const WireEnd.board('A4'))) messages.add('$label : relie SDA à A4.');
        if (!net.same(WireEnd.part(c.id, 'scl'), const WireEnd.board('A5'))) messages.add('$label : relie SCL à A5.');
        if (!net.same(WireEnd.part(c.id, 'vcc'), vcc)) messages.add('$label : relie VCC à 5V.');
        if (!net.same(WireEnd.part(c.id, 'gnd'), gnd)) messages.add('$label : relie GND à GND.');
        break;
      default:
        break;
    }
  }
  return messages;
}
