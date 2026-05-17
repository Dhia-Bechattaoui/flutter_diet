/// Pure Dart, 100% web-safe and WASM-compatible helper for terminal coloring.
/// Has zero external or platform dependencies.
class Ansi {
  static const bool enabled = true;

  static String bold(String text) => enabled ? '\x1B[1m$text\x1B[22m' : text;
  static String dim(String text) => enabled ? '\x1B[2m$text\x1B[22m' : text;
  static String red(String text) => enabled ? '\x1B[31m$text\x1B[39m' : text;
  static String green(String text) => enabled ? '\x1B[32m$text\x1B[39m' : text;
  static String yellow(String text) => enabled ? '\x1B[33m$text\x1B[39m' : text;
  static String magenta(String text) =>
      enabled ? '\x1B[35m$text\x1B[39m' : text;
  static String cyan(String text) => enabled ? '\x1B[36m$text\x1B[39m' : text;
  static String lightRed(String text) =>
      enabled ? '\x1B[91m$text\x1B[39m' : text;
  static String lightGreen(String text) =>
      enabled ? '\x1B[92m$text\x1B[39m' : text;
  static String lightYellow(String text) =>
      enabled ? '\x1B[93m$text\x1B[39m' : text;
  static String lightCyan(String text) =>
      enabled ? '\x1B[96m$text\x1B[39m' : text;
  static String bgDarkGray(String text) =>
      enabled ? '\x1B[100m$text\x1B[49m' : text;
}
