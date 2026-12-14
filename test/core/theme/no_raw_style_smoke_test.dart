import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Phase 6: features/shared 위젯에 금지 하드코딩 패턴이 없는지 검사.
void main() {
  const roots = [
    'lib/features',
    'lib/shared/widgets',
  ];

  final banned = <RegExp>[
    RegExp(r'fontSize:\s*\d'),
    RegExp(r'SizedBox\(\s*(width|height):\s*\d'),
    RegExp(r'EdgeInsets\.all\(\s*\d'),
    RegExp(r'horizontal:\s*\d+'),
    RegExp(r'vertical:\s*\d+'),
    RegExp(r'Color\(0x'),
  ];

  test('UI 소스에 숫자 하드코딩 패턴이 없다', () {
    final hits = <String>[];
    for (final root in roots) {
      for (final file in Directory(root).listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          for (final re in banned) {
            if (re.hasMatch(line)) {
              hits.add('${file.path}:${i + 1}: $line');
            }
          }
        }
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}
