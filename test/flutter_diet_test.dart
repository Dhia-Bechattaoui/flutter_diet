import 'dart:io';
import 'package:flutter_diet/flutter_diet.dart';
import 'package:test/test.dart';

void main() {
  group('SizeNode Tests', () {
    test('Parses shorthand JSON keys correctly', () {
      final json = {
        'n': 'package:flutter',
        'v': 2500000,
        'children': [
          {'n': 'src/widgets', 'v': 1500000},
          {'n': 'src/rendering', 'v': 1000000},
        ],
      };

      final node = SizeNode.fromJson(json);

      expect(node.name, equals('package:flutter'));
      expect(node.value, equals(2500000));
      expect(node.children, hasLength(2));
      expect(node.children[0].name, equals('src/widgets'));
      expect(node.children[0].value, equals(1500000));
      expect(node.children[1].name, equals('src/rendering'));
      expect(node.children[1].value, equals(1000000));
    });

    test('Parses longhand JSON keys correctly', () {
      final json = {
        'name': 'Assets',
        'value': 1048576,
        'children': [
          {'name': 'assets/images/logo.png', 'size': 524288},
        ],
      };

      final node = SizeNode.fromJson(json);

      expect(node.name, equals('Assets'));
      expect(node.value, equals(1048576));
      expect(node.children, hasLength(1));
      expect(node.children[0].name, equals('assets/images/logo.png'));
      expect(node.children[0].value, equals(524288));
    });

    test('Classification helpers identify types correctly', () {
      final packageNode = SizeNode(name: 'package:provider', value: 100);
      final assetNode = SizeNode(name: 'assets/images/icon.png', value: 200);
      final nativeNode = SizeNode(name: 'libapp.so', value: 300);
      final genericNode = SizeNode(name: 'main.dart', value: 400);

      expect(packageNode.isPackage, isTrue);
      expect(packageNode.isAsset, isFalse);
      expect(packageNode.isNativeLib, isFalse);

      expect(assetNode.isPackage, isFalse);
      expect(assetNode.isAsset, isTrue);
      expect(assetNode.isNativeLib, isFalse);

      expect(nativeNode.isPackage, isFalse);
      expect(nativeNode.isAsset, isFalse);
      expect(nativeNode.isNativeLib, isTrue);

      expect(genericNode.isPackage, isFalse);
      expect(genericNode.isAsset, isFalse);
      expect(genericNode.isNativeLib, isFalse);
    });

    test('Human-readable bytes formatting is beautiful', () {
      expect(SizeNode.formatBytes(0), equals('0 B'));
      expect(SizeNode.formatBytes(500), equals('500 B'));
      expect(SizeNode.formatBytes(1024), equals('1.00 KB'));
      expect(SizeNode.formatBytes(1024 * 1024), equals('1.00 MB'));
      expect(
        SizeNode.formatBytes((2.5 * 1024 * 1024).toInt()),
        equals('2.50 MB'),
      );
      expect(SizeNode.formatBytes(1024 * 1024 * 1024), equals('1.00 GB'));
    });

    test('Recursively finds nodes matching substring query', () {
      final root = SizeNode(
        name: 'Root',
        value: 1000,
        children: [
          SizeNode(
            name: 'package:flutter',
            value: 600,
            children: [SizeNode(name: 'package:flutter/widgets', value: 400)],
          ),
          SizeNode(name: 'package:path', value: 200),
          SizeNode(name: 'assets/images/logo.png', value: 200),
        ],
      );

      final flutterMatches = root.findNodes('flutter');
      expect(flutterMatches, hasLength(2));
      expect(flutterMatches[0].name, equals('package:flutter'));
      expect(flutterMatches[1].name, equals('package:flutter/widgets'));

      final logoMatches = root.findNodes('logo.png');
      expect(logoMatches, hasLength(1));
      expect(logoMatches[0].name, equals('assets/images/logo.png'));
    });
  });

  group('SizeParser Tests', () {
    test('Throws SizeParserException for missing files', () async {
      await expectLater(
        SizeParser.parseFile('non_existent_file.json'),
        throwsA(isA<SizeParserException>()),
      );
    });

    test('Throws FormatException for empty files', () async {
      final tempFile = File('test_empty.json')..writeAsStringSync('');
      try {
        await expectLater(
          SizeParser.parseFile(tempFile.path),
          throwsA(isA<FormatException>()),
        );
      } finally {
        if (tempFile.existsSync()) tempFile.deleteSync();
      }
    });

    test('Throws FormatException for invalid JSON', () async {
      final tempFile = File('test_invalid.json')
        ..writeAsStringSync('{invalid: json}');
      try {
        await expectLater(
          SizeParser.parseFile(tempFile.path),
          throwsA(isA<FormatException>()),
        );
      } finally {
        if (tempFile.existsSync()) tempFile.deleteSync();
      }
    });

    test('Parses correct Map root JSON structure', () async {
      final tempFile = File('test_valid_map.json')
        ..writeAsStringSync('{"n": "Root", "v": 1000, "children": []}');

      try {
        final node = await SizeParser.parseFile(tempFile.path);
        expect(node.name, equals('Root'));
        expect(node.value, equals(1000));
        expect(node.children, isEmpty);
      } finally {
        if (tempFile.existsSync()) tempFile.deleteSync();
      }
    });

    test(
      'Parses correct List root JSON structure and groups into Root',
      () async {
        final tempFile = File('test_valid_list.json')
          ..writeAsStringSync(
            '[{"n": "AOT", "v": 400}, {"n": "Assets", "v": 600}]',
          );

        try {
          final node = await SizeParser.parseFile(tempFile.path);
          expect(node.name, equals('Root'));
          expect(node.value, equals(1000));
          expect(node.children, hasLength(2));
          expect(node.children[0].name, equals('AOT'));
          expect(node.children[0].value, equals(400));
          expect(node.children[1].name, equals('Assets'));
          expect(node.children[1].value, equals(600));
        } finally {
          if (tempFile.existsSync()) tempFile.deleteSync();
        }
      },
    );
  });

  group('SizeBudget & BudgetGuard Tests', () {
    test('Parses raw sizes and human-readable units accurately', () {
      expect(
        SizeBudget.fromMap({'name': 't', 'max_size': 100}).maxSize,
        equals(100),
      );
      expect(
        SizeBudget.fromMap({'name': 't', 'max_size': '500'}).maxSize,
        equals(500),
      );
      expect(
        SizeBudget.fromMap({'name': 't', 'max_size': '2KB'}).maxSize,
        equals(2048),
      );
      expect(
        SizeBudget.fromMap({'name': 't', 'max_size': '2K'}).maxSize,
        equals(2048),
      );
      expect(
        SizeBudget.fromMap({'name': 't', 'max_size': '1.5MB'}).maxSize,
        equals(1.5 * 1024 * 1024),
      );
      expect(
        SizeBudget.fromMap({'name': 't', 'max_size': '1.5M'}).maxSize,
        equals(1.5 * 1024 * 1024),
      );
      expect(
        SizeBudget.fromMap({'name': 't', 'max_size': '1GB'}).maxSize,
        equals(1024 * 1024 * 1024),
      );
    });

    test('BudgetGuard correctly flags budget violations', () {
      final root = SizeNode(
        name: 'Root',
        value: 1000,
        children: [
          SizeNode(name: 'Dart AOT', value: 600),
          SizeNode(name: 'Assets', value: 400),
        ],
      );

      final budgets = [
        SizeBudget(
          name: 'Root',
          maxSize: 900,
          rawMaxSize: '900B',
        ), // Over budget
        SizeBudget(
          name: 'Assets',
          maxSize: 500,
          rawMaxSize: '500B',
        ), // Under budget
      ];

      final guard = BudgetGuard();
      final allPassed = guard.checkBudgets(root, budgets);

      expect(allPassed, isFalse);
    });

    test('BudgetGuard passes when all budgets are within limits', () {
      final root = SizeNode(
        name: 'Root',
        value: 1000,
        children: [
          SizeNode(name: 'Dart AOT', value: 600),
          SizeNode(name: 'Assets', value: 400),
        ],
      );

      final budgets = [
        SizeBudget(name: 'Root', maxSize: 1100, rawMaxSize: '1100B'), // OK
        SizeBudget(name: 'Assets', maxSize: 500, rawMaxSize: '500B'), // OK
      ];

      final guard = BudgetGuard();
      final allPassed = guard.checkBudgets(root, budgets);

      expect(allPassed, isTrue);
    });
  });
}
