import 'dart:io';
import 'package:args/args.dart';
import 'package:mason_logger/mason_logger.dart';
import 'package:flutter_diet/flutter_diet.dart';

const version = '0.0.1';

/// Wrapper that adapts mason_logger's Logger to our platform-agnostic DietLogger.
class MasonDietLogger implements DietLogger {
  final Logger _logger;
  MasonDietLogger(this._logger);

  @override
  void info(String message) => _logger.info(message);

  @override
  void warn(String message) => _logger.warn(message);

  @override
  void err(String message) => _logger.err(message);
}

void main(List<String> arguments) async {
  final logger = Logger();

  // Create main command line parser
  final parser = ArgParser()
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Print this usage information.',
    )
    ..addFlag(
      'version',
      abbr: 'v',
      negatable: false,
      help: 'Print the current version.',
    );

  // Create subcommands
  parser.addCommand('init');

  final analyzeParser = parser.addCommand('analyze')
    ..addOption(
      'max-depth',
      abbr: 'd',
      defaultsTo: '3',
      help: 'Maximum depth of the tree to display.',
    )
    ..addOption(
      'min-size',
      abbr: 'm',
      defaultsTo: '10KB',
      help: 'Minimum size threshold of nodes to display (e.g., 100KB, 1MB).',
    )
    ..addOption(
      'query',
      abbr: 'q',
      help: 'Filter and highlight node names matching a search query.',
    )
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Print analyze command usage information.',
    );

  final checkParser = parser.addCommand('check')
    ..addOption(
      'config',
      abbr: 'c',
      defaultsTo: 'diet_config.yaml',
      help: 'Path to the budget configuration file.',
    )
    ..addOption(
      'file',
      abbr: 'f',
      help: 'Path to the size analysis JSON file (overrides diet_config.yaml).',
    )
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Print check command usage information.',
    );

  try {
    final results = parser.parse(arguments);

    // 1. Handle global flags
    if (results['version'] as bool) {
      logger.info('flutter_diet version: $version');
      exit(0);
    }

    if (results['help'] as bool || results.command == null) {
      _printHelp(parser, logger);
      exit(0);
    }

    // 2. Handle subcommands
    final command = results.command!;
    final commandName = command.name;

    if (commandName == 'init') {
      await _handleInit(logger);
    } else if (commandName == 'analyze') {
      await _handleAnalyze(command, analyzeParser, logger);
    } else if (commandName == 'check') {
      await _handleCheck(command, checkParser, logger);
    }
  } on ArgParserException catch (e) {
    logger.err('Error parsing arguments: ${e.message}');
    logger.info('');
    _printHelp(parser, logger);
    exit(1);
  } catch (e, stackTrace) {
    logger.err('An unexpected error occurred: $e');
    logger.info(styleDim.wrap(stackTrace.toString())!);
    exit(1);
  }
}

/// Print the main help menu.
void _printHelp(ArgParser parser, Logger logger) {
  logger.info('');
  logger.info(
    styleBold.wrap(
      cyan.wrap('🥦 FLUTTER DIET - App Size Analyzer & CI/CD Guard'),
    )!,
  );
  logger.info(
    'A beautiful Dart CLI tool to parse, visualize, and budget your Flutter app sizes.',
  );
  logger.info('');
  logger.info(styleBold.wrap('Usage:'));
  logger.info('  flutter_diet <command> [arguments]');
  logger.info('');
  logger.info(styleBold.wrap('Global options:'));
  logger.info(parser.usage);
  logger.info('');
  logger.info(styleBold.wrap('Available commands:'));
  logger.info(
    '  ${styleBold.wrap('init')}       Generate a default diet_config.yaml configuration file.',
  );
  logger.info(
    '  ${styleBold.wrap('analyze')}    Visualize the heaviness of your dependencies and assets in a beautiful terminal tree.',
  );
  logger.info(
    '  ${styleBold.wrap('check')}      Enforce size budgets and guard your CI/CD pipelines against size bloat.',
  );
  logger.info('');
  logger.info(
    'Run "flutter_diet <command> --help" for more information about a command.',
  );
}

/// Handle the init command to bootstrap config file.
Future<void> _handleInit(Logger logger) async {
  const configPath = 'diet_config.yaml';
  final file = File(configPath);

  if (file.existsSync()) {
    logger.info('Configuration file already exists at "$configPath".');
    exit(0);
  }

  try {
    await BudgetGuard.createDefaultConfig(configPath);
    logger.info(
      '${lightGreen.wrap('✓')} Successfully generated default configuration file: ${lightCyan.wrap(configPath)}',
    );
    logger.info(
      'Review this file to define your build size thresholds and CI/CD targets.',
    );
    exit(0);
  } catch (e) {
    logger.err('Failed to create default configuration file: $e');
    exit(1);
  }
}

/// Handle the analyze command to render tree.
Future<void> _handleAnalyze(
  ArgResults commandResults,
  ArgParser analyzeParser,
  Logger logger,
) async {
  if (commandResults['help'] as bool) {
    logger.info('');
    logger.info(styleBold.wrap(cyan.wrap('analyze command usage:'))!);
    logger.info('  flutter_diet analyze [file.json] [arguments]');
    logger.info('');
    logger.info(analyzeParser.usage);
    exit(0);
  }

  // 1. Determine size analysis file path
  String? filePath;
  if (commandResults.rest.isNotEmpty) {
    filePath = commandResults.rest.first;
  } else {
    // If no path was supplied explicitly, try to load it from diet_config.yaml
    const configPath = 'diet_config.yaml';
    final configFile = File(configPath);
    if (configFile.existsSync()) {
      try {
        final config = await BudgetGuard(
          logger: MasonDietLogger(logger),
        ).loadConfig(configPath);
        filePath = config['analysis_file'] as String?;
      } catch (_) {
        // Fallback silently if config is malformed during a general run
      }
    }

    // Default fallback path
    filePath ??= 'build/apk-code-size-analysis_01.json';
  }

  // 2. Parse options
  final maxDepthStr = commandResults['max-depth'] as String;
  final maxDepth = int.tryParse(maxDepthStr);
  if (maxDepth == null || maxDepth < 0) {
    logger.err(
      'Invalid max-depth option: "$maxDepthStr". Must be a non-negative integer.',
    );
    exit(1);
  }

  final minSizeStr = commandResults['min-size'] as String;
  int minBytes = 0;
  try {
    // We can parse it using the static helper of SizeBudget (which contains the parsing logic)
    // We create a dummy budget or invoke the parser
    minBytes = SizeBudget.fromMap({
      'name': 'temp',
      'max_size': minSizeStr,
    }).maxSize;
  } catch (e) {
    logger.err(
      'Invalid min-size option format: "$minSizeStr". Examples: 100KB, 2.5MB, 1024.',
    );
    exit(1);
  }

  final query = commandResults['query'] as String?;

  // 3. Parse and render
  final progress = logger.progress(
    'Parsing size analysis file at "$filePath"...',
  );
  try {
    final rootNode = await SizeParser.parseFile(filePath);
    progress.complete('Analysis file successfully parsed.');

    TreeRenderer(logger: MasonDietLogger(logger)).render(
      rootNode,
      maxDepth: maxDepth,
      minBytes: minBytes,
      searchPattern: query,
    );
    exit(0);
  } on SizeParserException catch (e) {
    progress.fail('Failed to locate or read the analysis file.');
    logger.err(e.message);
    exit(1);
  } on FormatException catch (e) {
    progress.fail('Malformed size analysis file.');
    logger.err(e.message);
    exit(1);
  } catch (e) {
    progress.fail('An unexpected error occurred during size tree parsing.');
    logger.err(e.toString());
    exit(1);
  }
}

/// Handle the check command for CI/CD guarding.
Future<void> _handleCheck(
  ArgResults commandResults,
  ArgParser checkParser,
  Logger logger,
) async {
  if (commandResults['help'] as bool) {
    logger.info('');
    logger.info(styleBold.wrap(cyan.wrap('check command usage:'))!);
    logger.info('  flutter_diet check [arguments]');
    logger.info('');
    logger.info(checkParser.usage);
    exit(0);
  }

  final configPath = commandResults['config'] as String;
  final overrideFilePath = commandResults['file'] as String?;

  // 1. Load configuration budgets
  Map<String, dynamic> config;
  try {
    config = await BudgetGuard(
      logger: MasonDietLogger(logger),
    ).loadConfig(configPath);
  } on FormatException catch (e) {
    logger.err(e.message);
    logger.info('');
    if (e.message.contains('not found')) {
      logger.info(
        'Suggestion: Run ${styleBold.wrap('flutter_diet init')} to generate a default configuration file.',
      );
    }
    exit(1);
  } catch (e) {
    logger.err('Failed to read configuration: $e');
    exit(1);
  }

  final budgets = config['budgets'] as List<SizeBudget>;
  final configFilePath = config['analysis_file'] as String?;

  // 2. Resolve final size analysis file path
  final finalFilePath =
      overrideFilePath ??
      configFilePath ??
      'build/apk-code-size-analysis_01.json';

  // 3. Parse size analysis file
  final progress = logger.progress(
    'Parsing size analysis file at "$finalFilePath"...',
  );
  SizeNode rootNode;
  try {
    rootNode = await SizeParser.parseFile(finalFilePath);
    progress.complete('Analysis file successfully parsed.');
  } on SizeParserException catch (e) {
    progress.fail('Failed to locate or read the analysis file.');
    logger.err(e.message);
    exit(1);
  } on FormatException catch (e) {
    progress.fail('Malformed size analysis file.');
    logger.err(e.message);
    exit(1);
  } catch (e) {
    progress.fail('An unexpected error occurred during size tree parsing.');
    logger.err(e.toString());
    exit(1);
  }

  // 4. Run budget check and enforce exit codes
  final guard = BudgetGuard(logger: MasonDietLogger(logger));
  final allPassed = guard.checkBudgets(rootNode, budgets);

  if (allPassed) {
    exit(0);
  } else {
    exit(1);
  }
}
