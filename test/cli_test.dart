import 'dart:io';

import 'package:arcane_ui_cli/arcane_ui_cli.dart';
import 'package:arcane_ui_cli/src/boundaries.dart';
import 'package:arcane_ui_cli/src/inventory.dart';
import 'package:arcane_ui_cli/src/migration.dart';
import 'package:test/test.dart';

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('arcane_cli_'));
  tearDown(() => folder.deleteSync(recursive: true));
  test(
    'enum inventory distinguishes omissions, additions and index changes',
    () {
      final result = enumChanges(['a', 'b', 'c', 'd'], ['b', 'a', 'c', 'new']);
      expect(result.missing, ['d']);
      expect(result.added, ['new']);
      expect(result.moved, ['a', 'b']);
      expect(enumChanges(['a', 'b'], ['a', 'b', 'c']).moved, isEmpty);
      expect(enumChanges(['a', 'b'], ['x', 'a', 'b']).moved, ['a', 'b']);
    },
  );
  test('package boundaries report the shortest production path only', () {
    void check(Set<String> deps) =>
        validateDependencies(folder.path, 'app', deps, {'web'});
    expect(() => check({'web'}), throwsFormatException);
    File('${folder.path}/.dart_tool/package_graph.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('''{"packages":[
        {"name":"app","dependencies":["stale"],"devDependencies":["test"]},
        {"name":"test","dependencies":["web"]},
        {"name":"shared","dependencies":["portable"]},
        {"name":"portable","dependencies":["shared"]},
        {"name":"nested","dependencies":["platform"]},
        {"name":"platform","dependencies":["web"]}
      ]}''');
    check({'shared'});
    expect(
      () => check({'shared', 'nested', 'platform'}),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('app -> platform -> web'),
        ),
      ),
    );
  });
  test('rejects a conditional host import', () {
    File('${folder.path}/app.dart').writeAsStringSync(
      "export 'x.dart' if (dart.library.html) 'package:web/web.dart';",
    );
    expect(() => validateImports(folder.path), throwsFormatException);
  });
  Future<void> prepareSharedProject() async {
    File('${folder.path}/pubspec.yaml').writeAsStringSync("""
name: local_fixture
environment:
  sdk: ^3.13.0
dependencies:
  arcane_ui: ^0.1.0-beta.1
""");
    final resolved = await Process.run(Platform.resolvedExecutable, [
      'pub',
      'get',
      '--offline',
    ], workingDirectory: folder.path);
    expect(resolved.exitCode, 0, reason: resolved.stderr.toString());
  }

  test('an installed CLI retains mixed presses only on old imports', () async {
    await prepareSharedProject();
    final file = File('${folder.path}/press.dart');
    const source = """
import 'package:arcane_jaspr/arcane_jaspr.dart' as old show Button, ButtonType;
import 'package:arcane_ui/arcane_ui.dart' as shared;
final submit=old.Button(type:old.ButtonType.submit,onPressed:(){});
final link=old.Button.link(href:'/notes',onPressed:(){});
final existing=shared.Button(href:'/unchanged',onPressed:(){});
""";
    file.writeAsStringSync(source);
    await migrate(folder.path, file, write: true);
    final output = file.readAsStringSync();
    expect('preserveDefaultAction: true'.allMatches(output), hasLength(2));
    expect(output, contains("shared.Button(href:'/unchanged',onPressed:(){})"));
  });

  test('an installed CLI retains omitted section and toast defaults', () async {
    await prepareSharedProject();
    final file = File('${folder.path}/legacy.dart');
    const source = """
import 'package:arcane_jaspr/arcane_jaspr.dart' as old show ArcaneCarouselSection, ToastData, Text;
import 'package:arcane_ui/arcane_ui.dart' as shared;
final section=old.ArcaneCarouselSection(title:'Outer',carousel:old.ArcaneCarouselSection(title:'Inner',carousel:old.Text('Items')));
final fixed=old.ToastData(id:'old',message:'Done');
final other=old.ToastData(id:'chosen',message:'Other',position:.topCenter);
final current=shared.ToastData(id:'new',message:'Queue');
""";
    file.writeAsStringSync(source);
    await migrate(folder.path, file, write: true);
    final migrated = file.readAsStringSync();
    expect(
      'padding: const .symmetric(vertical: 64)'.allMatches(migrated),
      hasLength(2),
    );
    expect(
      migrated,
      contains("old.ToastData(position: .bottomRight, id:'old'"),
    );
    expect(migrated, contains("message:'Other',position:.topCenter"));
    expect(migrated, contains("shared.ToastData(id:'new'"));
  });

  test(
    'an installed CLI validates drawer units without the original package',
    () async {
      await prepareSharedProject();
      final file = File('${folder.path}/drawer.dart');
      const source = """
import 'package:arcane_jaspr/arcane_jaspr.dart' as old show ArcaneDrawer, Text;
import 'package:arcane_jaspr/arcane_jaspr.dart' as shared hide ArcaneDrawer;
import 'package:arcane_jaspr/flutter.dart' as shared show Widget;
import 'package:arcane_ui/arcane_ui.dart' as shared;

class ArcaneDrawer {
  const ArcaneDrawer({required String width});
}

const local = ArcaneDrawer(width: '15em');
final chosen = '40%';
final existing = shared.ArcaneDrawer.left(isOpen:false,width:chosen,child:shared.Text('Existing'));
const panel = old.ArcaneDrawer.right(isOpen:true,width:'35ch',child:old.Text('Tools'));
""";
      file.writeAsStringSync(source);
      await expectLater(
        migrate(folder.path, file, write: true),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'guidance',
            contains('DrawerSize'),
          ),
        ),
      );
      expect(file.readAsStringSync(), source);
      final valid = source.replaceFirst('35ch', 'min(35vw, 24rem)');
      file.writeAsStringSync(valid);
      await migrate(folder.path, file, write: true);
      expect(
        file.readAsStringSync(),
        valid
            .replaceAll(
              'arcane_jaspr/arcane_jaspr.dart',
              'arcane_ui/arcane_ui.dart',
            )
            .replaceFirst(
              'arcane_jaspr/flutter.dart',
              'arcane_ui/arcane_ui.dart',
            ),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'an installed CLI checks relative imports using the application context',
    () async {
      await prepareSharedProject();
      File('${folder.path}/labels.dart')
          .writeAsStringSync("const title = 'Project';");
      final file = File('${folder.path}/screen.dart')
        ..writeAsStringSync("""
import 'package:arcane_jaspr/arcane_jaspr.dart';
import 'labels.dart';
const section = ArcaneAccordion(items:[
  ArcaneAccordionItem(title:title, customContent: ArcaneGap.md()),
]);
""");
      await migrate(folder.path, file, write: true);
      final migrated = file.readAsStringSync();
      expect(migrated, contains('package:arcane_ui/arcane_ui.dart'));
      expect(migrated, contains("import 'labels.dart'"));
      expect(migrated, contains('ArcaneAccordionItem(title:title'));
    },
  );
  test('generation protects existing directories', () async {
    await expectLater(
      generate(await frameworkRoot(), folder.path),
      throwsA(isA<FileSystemException>()),
    );
  });
}
