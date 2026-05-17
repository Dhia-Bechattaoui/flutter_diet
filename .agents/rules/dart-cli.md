---
trigger: always_on
---

# Flutter Diet Rules

1. **Language:** Use Dart. All CLI code should reside in `bin/` and `lib/src/`.
2. **Formatting:** Strict adherence to `dart format`.
3. **No UI Dependencies:** Do not depend on `flutter` or any Flutter UI libraries. This is a pure Dart CLI tool.
4. **Error Handling:** Always gracefully handle missing files or malformed JSON inputs with helpful terminal error messages.
