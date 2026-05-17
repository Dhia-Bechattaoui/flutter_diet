import 'dart:convert';
import '../platform/file_helper.dart' as file_helper;
import 'size_node.dart';

/// Exception thrown by the [SizeParser] when reading or parsing fails.
class SizeParserException implements Exception {
  final String message;
  final String? filePath;

  SizeParserException(this.message, [this.filePath]);

  @override
  String toString() {
    if (filePath != null) {
      return "SizeParserException in '$filePath': $message";
    }
    return "SizeParserException: $message";
  }
}

/// Service to load and parse Flutter build size analysis JSON files.
class SizeParser {
  /// Loads and parses a JSON file from [filePath] into a [SizeNode] tree.
  /// Throws clear, user-friendly exceptions if the file is missing,
  /// empty, or malformed.
  static Future<SizeNode> parseFile(String filePath) async {
    bool exists;
    try {
      exists = file_helper.fileExists(filePath);
    } catch (_) {
      exists = false;
    }

    if (!exists) {
      throw SizeParserException(
        "Size analysis JSON file not found at the specified path: '$filePath'.\n"
        "Please ensure you've run 'flutter build <target> --analyze-size' and specified the correct path.",
        filePath,
      );
    }

    String content;
    try {
      content = await file_helper.readTextFile(filePath);
    } catch (e) {
      throw SizeParserException(
        "Failed to read the size analysis file at '$filePath'. Details: $e",
        filePath,
      );
    }

    try {
      return parseString(content);
    } catch (e) {
      if (e is FormatException) {
        throw FormatException(
          "Formatting issue in file at '$filePath':\n${e.message}",
        );
      }
      rethrow;
    }
  }

  /// Parses a size analysis JSON string into a [SizeNode] tree.
  /// Decoupled from file-system operations for programmatic library usage.
  static SizeNode parseString(String content) {
    if (content.trim().isEmpty) {
      throw const FormatException("The size analysis content is empty.");
    }

    dynamic jsonDecoded;
    try {
      jsonDecoded = jsonDecode(content);
    } on FormatException catch (e) {
      throw FormatException(
        "The string content is not a valid JSON document.\n"
        "Error details: ${e.message} (offset: ${e.offset}).",
      );
    }

    try {
      if (jsonDecoded is Map<String, dynamic>) {
        return SizeNode.fromJson(jsonDecoded);
      } else if (jsonDecoded is List) {
        // If the top-level is a List of objects, parse each map element
        final List<SizeNode> rootChildren = [];
        int totalValue = 0;

        for (final item in jsonDecoded) {
          if (item is Map<String, dynamic>) {
            final node = SizeNode.fromJson(item);
            rootChildren.add(node);
            totalValue += node.value;
          }
        }

        if (rootChildren.isEmpty) {
          throw const FormatException(
            "The size analysis JSON contains an empty list or has no valid map elements.",
          );
        }

        // If there's exactly one top-level item in the list, return that as the root
        if (rootChildren.length == 1) {
          return rootChildren.first;
        }

        // Otherwise, wrap them in a virtual "Root" node representing the entire build
        return SizeNode(
          name: 'Root',
          value: totalValue,
          children: rootChildren,
        );
      } else {
        throw FormatException(
          "Unsupported JSON root type: '${jsonDecoded.runtimeType}'. "
          "The content must contain either a JSON object or a JSON array.",
        );
      }
    } catch (e) {
      if (e is FormatException) rethrow;
      throw FormatException(
        "Failed to build the size tree structure from the JSON: $e",
      );
    }
  }
}
