import 'dart:io';

import 'package:path/path.dart' as p;

/// These comparisons compile the same fixture with both implementations.
String get workspaceRoot {
  final root = Platform.environment['ARCANE_JASPR_ROOT'];
  if (root == null ||
      !File(p.join(root, 'lib', 'arcane_jaspr.dart')).existsSync() ||
      !File(p.join(root, 'packages', 'arcane_ui', 'pubspec.yaml'))
          .existsSync()) {
    throw StateError(
      'Set ARCANE_JASPR_ROOT to the resolved Arcane Jaspr preview checkout. See README.md.',
    );
  }
  return p.absolute(root);
}
