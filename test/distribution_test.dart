import 'dart:convert';
import 'dart:io';

import 'package:arcane_ui_cli/arcane_ui_cli.dart';
import 'package:arcane_ui_cli/src/template.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  final files = (jsonDecode(
    File('lib/src/showcase.json').readAsStringSync(),
  ) as Map).cast<String, String>();

  test('the published generator bundles the complete template set', () {
    expect(files.keys, unorderedEquals(templateFiles));
    for (final path in templateFiles) {
      expect(files[path], isNotEmpty, reason: path);
    }
  });

  test('generated projects resolve framework packages from pub.dev', () {
    final cli = loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
    final hosted = cli['dependencies']['arcane_ui'] as String;
    final packages = <String>{};
    for (final part in ['app', 'web', 'native']) {
      final spec = loadYaml(files['$part/pubspec.yaml']!) as YamlMap;
      expect(spec, isNot(contains('dependency_overrides')));
      for (final group in ['dependencies', 'dev_dependencies']) {
        final dependencies = spec[group] as YamlMap;
        for (final entry in dependencies.entries) {
          if (entry.key.toString().startsWith('arcane_ui')) {
            packages.add(entry.key as String);
            expect(entry.value, hosted, reason: '$part / ${entry.key}');
          }
        }
      }
    }
    expect(
      packages,
      unorderedEquals([
        'arcane_ui',
        'arcane_ui_flutter',
        'arcane_ui_jaspr',
        'arcane_ui_test',
      ]),
    );
  });

  test('manual workflow covers all native targets plus standalone web', () {
    final doc = loadYaml(files[workflowTemplate]!) as YamlMap;
    expect(doc['on'], 'workflow_dispatch');
    expect(doc['permissions']['contents'], 'read');
    final jobs = doc['jobs'] as YamlMap;
    expect(jobs['web']['runs-on'], 'ubuntu-24.04');
    final matrix = jobs['native']['strategy']['matrix']['include'] as YamlList;
    expect(
      matrix.map(
        (entry) => entry['target'] == 'apk' ? 'android' : entry['target'],
      ),
      unorderedEquals(targets.where((target) => target != 'web')),
    );
    expect(
      matrix.singleWhere((job) => job['target'] == 'windows')['runner'],
      'windows-latest',
    );
  });

  test('generated native tests include their local imports', () {
    final imports = RegExp(r"^import '([^']+)'", multiLine: true);
    for (final path in projectFiles.where(
      (name) => name.startsWith('native/') && name.endsWith('_test.dart'),
    )) {
      for (final match in imports.allMatches(files[path]!)) {
        final uri = Uri.parse(match[1]!);
        if (uri.hasScheme) continue;
        final relative = Uri.parse(path).resolveUri(uri).path;
        expect(projectFiles, contains(relative), reason: 'Imported by $path');
      }
    }
  });

  test('generated browser checks ship with the workflow that runs them', () {
    final manifest = loadYaml(files['test/package.json']!) as YamlMap;
    final workflow = files[workflowTemplate]!;
    for (final script in ['test', 'test:webkit']) {
      final command = manifest['scripts'][script] as String;
      expect(
        workflow,
        contains(script == 'test' ? 'npm test' : 'npm run $script'),
      );
      final scripts = RegExp(r'node ([\w.-]+\.cjs)').allMatches(command);
      expect(scripts, isNotEmpty);
      for (final match in scripts) {
        final path = 'test/${match[1]}';
        expect(projectFiles, contains(path));
        expect(files.containsKey(path), isTrue);
      }
    }
    expect(projectFiles, contains('test/site.cjs'));
    final imports = RegExp(r"""require\(\s*['"](\.\.?/[^'"]+)['"]\s*\)""");
    for (final path in projectFiles.where((path) => path.endsWith('.cjs'))) {
      final source = files[path]!;
      for (final match in imports.allMatches(source)) {
        final relative = Uri.parse(path).resolve(match[1]!).path;
        expect(projectFiles, contains(relative), reason: 'Required by $path');
        expect(files.containsKey(relative), isTrue);
      }
    }
    expect(workflow, contains('playwright install --with-deps webkit'));
  });

  test('rejects duplicate and unknown generation options', () async {
    for (final args in [
      ['--ci', '--ci', 'demo'],
      ['--unknown'],
      ['demo', '--help'],
    ]) {
      await expectLater(runArcane(['create', ...args]), throwsArgumentError);
    }
  });
}
