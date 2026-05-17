import 'dart:math';

/// Represents a node in the Flutter build size analysis tree.
class SizeNode {
  final String name;
  final int value;
  final List<SizeNode> children;

  SizeNode({required this.name, required this.value, this.children = const []});

  /// Factory constructor to parse a node from a JSON map safely.
  factory SizeNode.fromJson(Map<String, dynamic> json) {
    // Standard key variations: 'n' or 'name' for node name
    final name = json['n'] as String? ?? json['name'] as String? ?? 'Unknown';

    // Standard key variations: 'v', 'value', or 'size' for byte size
    int value = 0;
    final dynamic rawValue = json['v'] ?? json['value'] ?? json['size'];
    if (rawValue is num) {
      value = rawValue.toInt();
    } else if (rawValue is String) {
      value = int.tryParse(rawValue) ?? 0;
    }

    // Parse children recursively
    final List<SizeNode> childrenList = [];
    final dynamic rawChildren = json['children'];
    if (rawChildren is List) {
      for (final child in rawChildren) {
        if (child is Map<String, dynamic>) {
          childrenList.add(SizeNode.fromJson(child));
        }
      }
    }

    return SizeNode(name: name, value: value, children: childrenList);
  }

  /// Returns whether this node is a Dart package reference.
  bool get isPackage => name.startsWith('package:');

  /// Returns whether this node represents native library code (e.g. .so, .dylib, .dll files).
  bool get isNativeLib =>
      name.endsWith('.so') ||
      name.contains('libapp.so') ||
      name.contains('.dylib');

  /// Returns whether this node represents an asset or resource.
  bool get isAsset =>
      name.startsWith('assets/') ||
      name.contains('assets/') ||
      name.endsWith('.png') ||
      name.endsWith('.jpg') ||
      name.endsWith('.ttf') ||
      name.endsWith('.json') ||
      name.endsWith('.otf');

  /// Converts the node's size in bytes to a beautiful human-readable format.
  String get humanSize => formatBytes(value);

  /// Helper utility to format bytes into a beautiful, human-readable string.
  static String formatBytes(int bytes, [int decimals = 2]) {
    if (bytes <= 0) return '0 B';
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
    final i = (log(bytes) / log(1024)).floor();
    final double size = bytes / pow(1024, i);
    // Avoid showing decimal places for bytes
    final actualDecimals = i == 0 ? 0 : decimals;
    return '${size.toStringAsFixed(actualDecimals)} ${suffixes[i]}';
  }

  /// Recursively searches the tree for nodes matching the given query/criteria.
  /// Matches against name (exact or substring).
  List<SizeNode> findNodes(String query) {
    final List<SizeNode> matches = [];
    if (name.toLowerCase() == query.toLowerCase() ||
        name.toLowerCase().contains(query.toLowerCase())) {
      matches.add(this);
    }
    for (final child in children) {
      matches.addAll(child.findNodes(query));
    }
    return matches;
  }
}
