import 'dart:io';

/// Native VM implementation of file helper using dart:io.
Future<String> readTextFile(String path) async {
  return File(path).readAsString();
}

bool fileExists(String path) {
  return File(path).existsSync();
}

void writeTextFile(String path, String content) {
  File(path).writeAsStringSync(content);
}
