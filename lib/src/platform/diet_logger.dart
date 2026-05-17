/// Simple, platform-agnostic logger interface for flutter_diet.
/// Allows core library classes (like BudgetGuard and TreeRenderer)
/// to log message trees without depending on any platform-specific CLI loggers.
abstract class DietLogger {
  void info(String message);
  void warn(String message);
  void err(String message);
}

/// Fallback logger that outputs using Dart's standard print function.
class PrintDietLogger implements DietLogger {
  const PrintDietLogger();

  @override
  void info(String message) => print(message);

  @override
  void warn(String message) => print(message);

  @override
  void err(String message) => print(message);
}
