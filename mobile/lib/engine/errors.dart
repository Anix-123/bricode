class ArduinoError implements Exception {
  final String message;
  final int? line;
  final String kind;

  const ArduinoError(this.message, {this.line, this.kind = 'syntax'});

  @override
  String toString() => line == null ? message : 'Ligne $line : $message';
}

String formatArduinoError(Object error) {
  if (error is ArduinoError) return error.toString();
  if (error is Error) return 'Erreur interne du simulateur : $error';
  return error.toString();
}
