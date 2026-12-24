# arcane_ui_cli

Project generation, application checks, multi-device development, builds and migration tools for Arcane UI.

[Guide](https://timezone-llc.github.io/arcane_ui_cli/) · [API reference](https://pub.dev/documentation/arcane_ui_cli/latest/) · [pub.dev](https://pub.dev/packages/arcane_ui_cli)

Install the Dart and Flutter SDKs, then run these commands to create a project.

```sh
dart pub global activate jaspr_cli 0.23.5
dart pub global activate arcane_ui_cli 0.6.0
arcane doctor
arcane create field_notes
```

In the new directory run `arcane check`, `arcane build web` and `arcane run web macos` on macOS. Use a device ID from doctor on other systems. Run `arcane inventory` from a resolved Arcane Jaspr preview checkout.

For a project with manual GitHub Actions builds, use `arcane create field_notes --ci`. The bundled templates use hosted Arcane UI dependencies from pub.dev. The generated workflow builds web, Android, unsigned iOS, macOS, Windows and Linux artifacts. It does not submit builds or publish packages when you create the project.

Run `arcane verify-themes` in a generated project to validate the theme presets, renderer coverage and the web and Flutter tests. Install Node.js and npm, then set CHROME_EXECUTABLE to your Chromium executable. The command installs missing Playwright and axe-core dependencies in the project test folder. For mobile touch and desktop slider checks in WebKit, run `npm install && npx playwright install webkit` inside `test`, then run `arcane verify-themes --webkit` from the project root.

Use `arcane profile DEVICE_ID` on a desktop or physical phone. The generated app exercises the dashboard, virtual list and Ascii scene. Each run writes a new profile.json under native/build/arcane_profiles with separate scroll and scene measurements. The device ID comes from `arcane doctor`.

## Migrate an application

Work in a copy of the project. Add both `arcane_jaspr` and `arcane_ui` and run `dart pub get`. Preview a single file with `arcane migrate lib/controls.dart`, or migrate connected libraries together.

```sh
arcane migrate lib
arcane migrate lib --write
```

Review the printed proposal before using `--write`. Directory mode checks all selected Dart files together, including relative imports, package imports, re-exports, parts and unchanged consumers. It skips hidden entries, build directories, links, nested packages and files starting with the Dart generated-code header. A failed analysis leaves the source unchanged.

The migrator handles direct renderer imports as well as the main package import. For example, it converts `ArcaneNativeSelect` and `ArcaneNativeSelectOption` from `component/input/native_select.dart` into `ArcaneSelect` and `ArcaneSelectOption`. Highlighted specification rows and included or excluded feature rows keep their original flags. Review custom CSS and any unsupported arguments in the diagnostics.

Direct imports of PasswordPolicy, Colors, IconData, spacing presets and named family palettes can move into shared code. ArcaneDecoration accepts typed colors, borders and padding. The CLI converts literal hex colors, solid or dashed pixel borders with hex colors, and pixel padding. Resolve named palettes such as `ShadcnTheme.midnight.resolve()` before passing them into a shared provider. Review custom stylesheet options manually.

Keep platform code outside the selected directory. Move converted files into the generated app, leave browser dependencies in the web host and run `arcane check` from the project root.

Version 0.6.0 targets Dart 3.13. Use the same version of every Arcane UI package across the shared app and hosts. The 0.1.0 preview ran under Wine as a cross-compiled Windows x64 build. Version 0.6.0 has not been tested on Windows or on a physical phone.

## Develop the CLI

From this repository, run `dart pub get`, `dart analyze` and `dart test`. The project generator reads `lib/src/showcase.json`. The distribution tests check the bundle against `lib/src/template.dart`, including the generated manifests, workflow and browser helpers.

To test generation from a local checkout, run `dart run bin/arcane.dart create ../field_notes --ci` with Flutter on your path. Use an empty destination.

### Compare migrations with Arcane Jaspr

The optional tests under `integration/` compile examples with the original API and compare them with the migrated code. Set `ARCANE_JASPR_ROOT` to a local checkout of the [Arcane Jaspr preview](https://github.com/TimeZone-LLC/arcane_jaspr/tree/724140246fb783f50217f9876af8994715e325d1). Resolve the original packages before running the comparison.

```sh
export ARCANE_JASPR_ROOT=/path/to/arcane_jaspr
dart pub get --directory="$ARCANE_JASPR_ROOT"
dart pub get --directory="$ARCANE_JASPR_ROOT/packages/arcane_ui"
dart test integration
```

The [workspace tools](https://github.com/TimeZone-LLC/arcane_jaspr/tree/724140246fb783f50217f9876af8994715e325d1/packages/arcane_ui_cli/tool) generate icons and templates, measure widget coverage and stage the complete framework. Run those tools in the original checkout using its [release instructions](https://github.com/TimeZone-LLC/arcane_jaspr/blob/724140246fb783f50217f9876af8994715e325d1/doc/arcane_ui/release.md).
