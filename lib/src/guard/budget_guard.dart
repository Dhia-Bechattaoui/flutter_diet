import 'package:yaml/yaml.dart';
import '../parser/size_node.dart';
import '../platform/ansi.dart';
import '../platform/diet_logger.dart';
import '../platform/file_helper.dart' as file_helper;

/// Class representing a size budget rule.
class SizeBudget {
  final String name;
  final int maxSize;
  final String rawMaxSize;

  SizeBudget({
    required this.name,
    required this.maxSize,
    required this.rawMaxSize,
  });

  /// Parse size budget from a YAML map.
  factory SizeBudget.fromMap(Map<dynamic, dynamic> map) {
    final name = map['name'] as String? ?? '';
    final dynamic rawMaxSize = map['max_size'] ?? map['limit'] ?? 0;

    if (name.isEmpty) {
      throw const FormatException("Budget rule is missing a 'name' field.");
    }

    return SizeBudget(
      name: name,
      maxSize: _parseSizeToBytes(rawMaxSize),
      rawMaxSize: rawMaxSize.toString(),
    );
  }

  /// Helper to convert human-readable sizes (like 15MB, 500KB) into bytes.
  static int _parseSizeToBytes(dynamic sizeInput) {
    if (sizeInput is num) return sizeInput.toInt();
    if (sizeInput is String) {
      final cleaned = sizeInput.replaceAll(RegExp(r'\s+'), '').toUpperCase();
      final doubleVal = double.tryParse(
        cleaned.replaceAll(RegExp(r'[A-Z]'), ''),
      );
      if (doubleVal == null) {
        throw FormatException("Invalid budget size limit: '$sizeInput'");
      }

      if (cleaned.endsWith('GB') || cleaned.endsWith('G')) {
        return (doubleVal * 1024 * 1024 * 1024).toInt();
      } else if (cleaned.endsWith('MB') || cleaned.endsWith('M')) {
        return (doubleVal * 1024 * 1024).toInt();
      } else if (cleaned.endsWith('KB') || cleaned.endsWith('K')) {
        return (doubleVal * 1024).toInt();
      } else if (cleaned.endsWith('B')) {
        return doubleVal.toInt();
      } else {
        return doubleVal.toInt(); // Assume raw bytes if no suffix
      }
    }
    throw FormatException(
      "Unsupported size budget type: ${sizeInput.runtimeType}",
    );
  }
}

/// Result of checking a budget rule.
class BudgetCheckResult {
  final SizeBudget budget;
  final List<SizeNode> matchedNodes;
  final bool isExceeded;
  final String details;

  BudgetCheckResult({
    required this.budget,
    required this.matchedNodes,
    required this.isExceeded,
    required this.details,
  });
}

/// The CI/CD Guard that enforces sizes based on a diet config yaml.
class BudgetGuard {
  final DietLogger _logger;

  BudgetGuard({DietLogger? logger})
    : _logger = logger ?? const PrintDietLogger();

  /// Loads the configuration file from [configPath] and returns the default analysis file path
  /// and the list of size budgets.
  Future<Map<String, dynamic>> loadConfig(String configPath) async {
    bool exists;
    try {
      exists = file_helper.fileExists(configPath);
    } catch (_) {
      exists = false;
    }

    if (!exists) {
      throw FormatException(
        "Configuration file not found at '$configPath'.\n"
        "Please create a 'diet_config.yaml' or specify the path to a valid config file.",
      );
    }

    String content;
    try {
      content = await file_helper.readTextFile(configPath);
    } catch (e) {
      throw FormatException(
        "Failed to read the config file at '$configPath'. Details: $e",
      );
    }

    try {
      final doc = loadYaml(content);
      if (doc == null) {
        return {'analysis_file': null, 'budgets': <SizeBudget>[]};
      }

      if (doc is! YamlMap) {
        throw const FormatException("Config file root must be a YAML object.");
      }

      final String? analysisFile = doc['analysis_file'] as String?;
      final List<SizeBudget> budgets = [];

      final dynamic rawBudgets = doc['budgets'] ?? doc['rules'];
      if (rawBudgets is YamlList) {
        for (final item in rawBudgets) {
          if (item is YamlMap) {
            budgets.add(SizeBudget.fromMap(item));
          }
        }
      }

      return {'analysis_file': analysisFile, 'budgets': budgets};
    } catch (e) {
      if (e is FormatException) rethrow;
      throw FormatException(
        "Failed to parse 'diet_config.yaml' file. Please ensure it's valid YAML.\n"
        "Details: $e",
      );
    }
  }

  /// Runs the budget check against the parsed [rootNode] of the size tree.
  ///
  /// Returns `true` if all budgets pass, `false` otherwise.
  bool checkBudgets(SizeNode rootNode, List<SizeBudget> budgets) {
    _logger.info('');
    _logger.info(Ansi.bold(Ansi.cyan('🚀 RUNNING FLUTTER DIET BUDGET CHECKS')));
    _logger.info(
      Ansi.dim('--------------------------------------------------'),
    );

    if (budgets.isEmpty) {
      _logger.warn('⚠️ No budget rules found in your configuration file.');
      _logger.info(
        'Add rules under the "budgets" key to start guarding your app size.',
      );
      _logger.info(
        Ansi.dim('--------------------------------------------------'),
      );
      return true;
    }

    final List<BudgetCheckResult> results = [];
    int failuresCount = 0;

    for (final budget in budgets) {
      // Find matching nodes in the tree
      final matched = rootNode.findNodes(budget.name);

      if (matched.isEmpty) {
        results.add(
          BudgetCheckResult(
            budget: budget,
            matchedNodes: [],
            isExceeded: false,
            details: Ansi.dim('⚠ No matching node found in analysis tree'),
          ),
        );
        continue;
      }

      // Check sizes for all matched nodes
      bool exceeded = false;
      final List<String> nodeDetails = [];

      for (final node in matched) {
        final nodeExceeded = node.value > budget.maxSize;
        if (nodeExceeded) {
          exceeded = true;
          final diff = node.value - budget.maxSize;
          nodeDetails.add(
            "Node '${Ansi.lightCyan(node.name)}' size is ${Ansi.red(node.humanSize)} "
            "(limit: ${budget.rawMaxSize}, ${Ansi.red('exceeded by ${SizeNode.formatBytes(diff)}')})",
          );
        } else {
          nodeDetails.add(
            "Node '${Ansi.lightCyan(node.name)}' size is ${Ansi.green(node.humanSize)} "
            "(limit: ${budget.rawMaxSize}) - ${Ansi.green('OK')}",
          );
        }
      }

      if (exceeded) {
        failuresCount++;
      }

      results.add(
        BudgetCheckResult(
          budget: budget,
          matchedNodes: matched,
          isExceeded: exceeded,
          details: nodeDetails.join('\n'),
        ),
      );
    }

    // Print Report
    for (final result in results) {
      final icon = result.matchedNodes.isEmpty
          ? Ansi.yellow('⚠')
          : result.isExceeded
          ? Ansi.red('✗')
          : Ansi.green('✓');

      final String budgetTitle = Ansi.bold("[Budget: '${result.budget.name}']");
      _logger.info('$icon $budgetTitle Limit: ${result.budget.rawMaxSize}');

      if (result.matchedNodes.isEmpty) {
        _logger.info('  ${result.details}');
      } else {
        // Indent details
        final lines = result.details.split('\n');
        for (final line in lines) {
          _logger.info('  $line');
        }
      }
      _logger.info('');
    }

    _logger.info(
      Ansi.dim('--------------------------------------------------'),
    );

    if (failuresCount > 0) {
      _logger.err(
        Ansi.bold(
          Ansi.red('❌ BUILD FAILED: $failuresCount size budget(s) exceeded!'),
        ),
      );
      _logger.info('');
      return false;
    } else {
      _logger.info(
        Ansi.bold(
          Ansi.green('✅ BUILD PASSED: All size budgets are within limits.'),
        ),
      );
      _logger.info('');
      return true;
    }
  }

  /// Helper to generate a default configuration file if none exists.
  static Future<void> createDefaultConfig(String path) async {
    bool exists;
    try {
      exists = file_helper.fileExists(path);
    } catch (_) {
      exists = false;
    }

    if (exists) return;

    file_helper.writeTextFile(
      path,
      "# flutter_diet configuration file\n"
      "\n"
      "# Default path to the size analysis JSON file generated by Flutter\n"
      "# E.g., generated via 'flutter build apk --analyze-size'\n"
      "analysis_file: build/apk-code-size-analysis_01.json\n"
      "\n"
      "# Budget rules to enforce in your CI/CD pipelines\n"
      "# Supports size formats: B, KB, MB, GB (or raw bytes numbers)\n"
      "budgets:\n"
      "  - name: \"Root\"\n"
      "    max_size: \"25MB\"\n"
      "    description: \"Enforce maximum total size of the final build\"\n"
      "\n"
      "  - name: \"Dart AOT\"\n"
      "    max_size: \"10MB\"\n"
      "    description: \"Enforce maximum compiled Dart code size\"\n"
      "\n"
      "  - name: \"Assets\"\n"
      "    max_size: \"8MB\"\n"
      "    description: \"Enforce maximum asset size\"\n"
      "\n"
      "  - name: \"package:flutter\"\n"
      "    max_size: \"5MB\"\n"
      "    description: \"Budget for core Flutter framework package size\"\n",
    );
  }
}
