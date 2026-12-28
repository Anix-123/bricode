/// Convertit une broche (numéro ou nom « A0 ») en numéro interne. A0 = 14 … A5 = 19.
int normalizePin(Object? pin) {
  if (pin is String) {
    final analog = RegExp(r'^A([0-5])$', caseSensitive: false).firstMatch(pin.trim());
    if (analog != null) return 14 + int.parse(analog.group(1)!);
    return int.tryParse(pin.trim()) ?? -1;
  }
  if (pin is num) return pin.toInt();
  return -1;
}

/// Nom lisible d'une broche : 14 → « A0 », 9 → « 9 ».
String pinLabel(Object? pin) {
  final n = normalizePin(pin);
  if (n >= 14 && n <= 19) return 'A${n - 14}';
  return '$n';
}

const Set<int> pwmPins = {3, 5, 6, 9, 10, 11};
