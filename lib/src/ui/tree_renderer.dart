import '../parser/size_node.dart';
import '../platform/ansi.dart';
import '../platform/diet_logger.dart';

/// Renders a beautiful terminal-based tree representation of the size analysis tree.
class TreeRenderer {
  final DietLogger _logger;

  TreeRenderer({DietLogger? logger})
    : _logger = logger ?? const PrintDietLogger();

  /// Renders the given [root] node to the terminal.
  ///
  /// Parameters:
  /// - [maxDepth]: The maximum depth of the tree to print (defaults to 3).
  /// - [minBytes]: Only print nodes with size equal to or larger than this threshold (defaults to 10 KB).
  /// - [searchPattern]: An optional string query to filter and highlight matching nodes.
  void render(
    SizeNode root, {
    int maxDepth = 3,
    int minBytes = 10 * 1024,
    String? searchPattern,
  }) {
    _logger.info('');
    _logger.info(Ansi.bold(Ansi.cyan('📊 FLUTTER DIET SIZE ANALYSIS TREE')));
    _logger.info(
      Ansi.dim('--------------------------------------------------'),
    );
    _logger.info(
      Ansi.dim(
        'Threshold: >= ${SizeNode.formatBytes(minBytes)} | Max Depth: $maxDepth',
      ),
    );
    _logger.info('');

    _renderNode(
      node: root,
      rootSize: root.value,
      prefix: '',
      isLast: true,
      depth: 0,
      maxDepth: maxDepth,
      minBytes: minBytes,
      searchPattern: searchPattern,
    );

    _logger.info('');
    _logger.info(
      Ansi.dim('--------------------------------------------------'),
    );
    _logger.info(
      Ansi.bold(
        '${Ansi.lightGreen('✓')} Total analyzed size: ${Ansi.lightCyan(root.humanSize)}',
      ),
    );
    _logger.info('');
  }

  void _renderNode({
    required SizeNode node,
    required int rootSize,
    required String prefix,
    required bool isLast,
    required int depth,
    required int maxDepth,
    required int minBytes,
    String? searchPattern,
  }) {
    if (depth > maxDepth) return;
    if (node.value < minBytes) return;

    // Determine unicode tree character
    final marker = depth == 0
        ? ''
        : isLast
        ? '└── '
        : '├── ';

    // Choose icon based on node type
    String icon = '⚡';
    if (depth == 0) {
      icon = '📱';
    } else if (node.name.toLowerCase() == 'dart aot' ||
        node.name.toLowerCase() == 'dart') {
      icon = '🎯';
    } else if (node.name.toLowerCase() == 'assets' || node.isAsset) {
      icon = '🎨';
    } else if (node.name.toLowerCase() == 'native libs' || node.isNativeLib) {
      icon = '⚙️';
    } else if (node.isPackage) {
      icon = '📦';
    } else if (node.children.isNotEmpty) {
      icon = '📁';
    } else {
      icon = '📄';
    }

    // Color the name based on node type/relevance
    String styledName = node.name;
    if (searchPattern != null &&
        node.name.toLowerCase().contains(searchPattern.toLowerCase())) {
      // Highlight search match
      styledName = Ansi.bgDarkGray(Ansi.bold(Ansi.lightYellow(node.name)));
    } else if (depth == 0) {
      styledName = Ansi.bold(Ansi.magenta(node.name));
    } else if (node.isPackage) {
      styledName = Ansi.bold(Ansi.cyan(node.name));
    } else if (node.isNativeLib) {
      styledName = Ansi.bold(Ansi.lightRed(node.name));
    } else if (node.isAsset) {
      styledName = Ansi.bold(Ansi.lightGreen(node.name));
    } else if (node.children.isNotEmpty) {
      styledName = Ansi.bold(node.name);
    } else {
      styledName = Ansi.dim(node.name);
    }

    // Color code the size based on weight
    String styledSize;
    if (node.value >= 5 * 1024 * 1024) {
      // 5 MB+
      styledSize = Ansi.red(node.humanSize);
    } else if (node.value >= 1 * 1024 * 1024) {
      // 1 MB+
      styledSize = Ansi.yellow(node.humanSize);
    } else if (node.value >= 100 * 1024) {
      // 100 KB+
      styledSize = Ansi.lightCyan(node.humanSize);
    } else {
      styledSize = Ansi.green(node.humanSize);
    }

    // Calculate percentage relative to root node
    final percentage = rootSize > 0 ? (node.value / rootSize) * 100 : 0.0;
    final percentageStr = percentage >= 0.1
        ? Ansi.dim(' [${percentage.toStringAsFixed(1)}%]')
        : '';

    // Print current node
    final indent = depth == 0 ? '' : prefix + marker;
    _logger.info('$indent$icon $styledName: $styledSize$percentageStr');

    // Recursively render children if not at max depth
    if (depth < maxDepth && node.children.isNotEmpty) {
      // Filter, sort by size descending
      final List<SizeNode> childrenToRender = node.children
          .where((child) => child.value >= minBytes)
          .toList();

      childrenToRender.sort((a, b) => b.value.compareTo(a.value));

      for (int i = 0; i < childrenToRender.length; i++) {
        final isChildLast = i == childrenToRender.length - 1;
        // The prefix for children depends on whether the current node is the last sibling at its level
        final nextPrefix = depth == 0
            ? ''
            : prefix + (isLast ? '    ' : '│   ');

        _renderNode(
          node: childrenToRender[i],
          rootSize: rootSize,
          prefix: nextPrefix,
          isLast: isChildLast,
          depth: depth + 1,
          maxDepth: maxDepth,
          minBytes: minBytes,
          searchPattern: searchPattern,
        );
      }
    }
  }
}
