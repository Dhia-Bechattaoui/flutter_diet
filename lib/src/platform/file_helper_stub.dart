/// Stub implementation of file helper for platforms without dart:io.
Future<String> readTextFile(String path) {
  throw UnsupportedError(
    "File system access is not supported on this platform.",
  );
}

bool fileExists(String path) {
  throw UnsupportedError(
    "File system access is not supported on this platform.",
  );
}

void writeTextFile(String path, String content) {
  throw UnsupportedError(
    "File system access is not supported on this platform.",
  );
}
