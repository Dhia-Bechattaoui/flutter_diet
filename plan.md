# Flutter Diet - Implementation Plan

## Goal
Create `flutter_diet`, a Dart CLI package designed to be the ultimate Flutter App Size Analyzer & CI/CD Guard. It parses the JSON output from `flutter build --analyze-size` and presents it directly in the terminal.

## Architecture

### 1. The CLI Core (`bin/flutter_diet.dart`)
- Command line interface using `args` package.
- `analyze <file.json>`: Render a local terminal tree.
- `check`: Run the CI/CD guard.

### 2. The JSON Parser (`lib/src/parser/`)
- Deserialization logic for Flutter's `apk-code-size-analysis_01.json` (Snapshot Data).
- Models for root, packages, and assets.

### 3. The Terminal UI (`lib/src/ui/`)
- Integration with `mason_logger` for colors.
- Custom rendering logic for hierarchical dependency trees.

### 4. The CI/CD Guard (`lib/src/guard/`)
- Parse a `diet_config.yaml` file to enforce size limits.
- Return exit code `1` if limits are exceeded.
