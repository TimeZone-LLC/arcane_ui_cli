## Getting started

The `arcane` command creates a shared Dart application with a Jaspr web host and a Flutter native host. Install the [Flutter SDK](https://docs.flutter.dev/get-started/install) first. The generator calls `flutter create` even when your first target is the browser. The beta was tested with Dart 3.13.7 and Flutter 3.47.9.

Install both command-line tools and check which targets your machine can run.

```sh
dart pub global activate jaspr_cli 0.23.5
dart pub global activate arcane_ui_cli 0.1.0-beta.1
arcane doctor
```

If your shell cannot find `arcane` or `jaspr`, add the Pub cache's `bin` directory to your `PATH`. The usual directory is `$HOME/.pub-cache/bin` on macOS and Linux or `%LOCALAPPDATA%\Pub\Cache\bin` on Windows. Reopen the terminal and run `arcane --help`.

`arcane doctor` prints the Dart and Jaspr versions, Flutter diagnostics, connected devices and available emulators. Keep the device IDs for the run and profile commands.

## Create your first project

From a directory where you keep projects, run the following commands. Choose a new destination. The name must start with a lowercase letter and contain only lowercase letters, digits and underscores.

```sh
arcane create field_notes --ci
cd field_notes
arcane check
arcane build web
arcane run web
```

Open the local URL printed by Jaspr. You should see a dashboard with links to the Gallery and Ascii examples. Type `q` and press Enter to stop the session.

The first web build generates the client options and checks the output. The optional `--ci` flag adds a manually triggered GitHub Actions workflow at `.github/workflows/arcane.yml`. To use it, commit the project to GitHub and start the workflow from the Actions tab. Creation alone leaves everything on your machine.

### Start from an existing checkout

If you cloned a generated app, or used `arcane create field_notes --no-pub` to inspect the manifests first, resolve each of the three packages. Run the following from the directory containing `arcane.yaml`.

```sh
dart pub get --directory=app
dart pub get --directory=web
flutter pub get --directory=native
arcane check
```

These commands also recover a project where the generator created the files but dependency resolution stopped midway. Running `create` again against the same directory will fail.

## Find the code to edit

The generated app shares the dashboard, gallery and Ascii examples across hosts. To see how this works, look for the `Dashboard` label in `app/lib/app.dart`, change it to `Notes` and save. Both hosts read that label from the same file. Restore it before running the starter tests, which look for the original text.

| Location | What belongs here |
| --- | --- |
| `arcane.yaml` | Project name and target list |
| `app/lib/` | Shared widgets, screen state, business rules and platform service calls |
| `web/lib/` | Jaspr server and client entry points, browser integrations |
| `native/lib/main.dart` | Flutter startup, native plugins and host services |
| `native/android/` and `native/ios/` | App IDs, permissions, entitlements and signing |
| `test/` | Browser automation, accessibility checks and platform helpers |

Run `arcane check` after changing dependencies. It reads the target list, checks package boundaries, verifies that each host uses the shared app and its own adapter, inspects shared imports and runs Dart analysis on `app/lib`.

If the error names a dependency chain, follow it from the shared package to the first host-specific library. For example, move a browser storage implementation into `web/lib` and request data through a platform service from `app/lib`. Resolve dependencies again after moving them.

## Run two hosts together

On a Mac with desktop development configured, start the browser and native app in a single terminal.

```sh
arcane run web macos
```

Replace `macos` with a connected Flutter device ID from `arcane doctor`. Use `web` for Jaspr. Each target may appear once. The CLI prefixes output with the target that produced it, which helps when a plugin fails on only one host.

Jaspr refreshes browser modules. The CLI watches Dart edits under `app/lib` and requests a Flutter reload after a short pause. In an interactive terminal, enter a command and press Enter.

| Input | Effect |
| --- | --- |
| `r` | Reload running Flutter sessions |
| `R` | Fully restart the Flutter apps and reset their in-memory state |
| `q` | Stop the session and its child processes |

After a plugin or manifest change, quit and start the command again. When a host exits, the CLI closes the other hosts in that session. Check the earliest error in the log.

To experiment with restoring browser state across a refresh, run `arcane run web --snapshot`. The generated browser service uses session storage for snapshot operations. Your app still needs to save and restore the values it cares about.

## Check themes and interactions

Use `arcane verify-themes` from a generated project after changing shared widgets or upgrading adapters. Install Node.js, npm and Chrome or Chromium. Set `CHROME_EXECUTABLE` to the browser executable on your system. For example, on macOS with Google Chrome installed, run

```sh
export CHROME_EXECUTABLE="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
arcane verify-themes
```

The command checks that the three packages resolve the same core library, inspects both renderers, runs the shared verifier and Flutter tests, builds the site and exercises server and browser tests. It installs missing Playwright and axe-core dependencies in `test/`. A successful run covers the generated scenarios. Add tests for your own screens as you replace the starter examples.

For additional WebKit touch and desktop coverage, install the browser once and rerun the suite.

```sh
cd test
npm install
npx playwright install webkit
cd ..
arcane verify-themes --webkit
```

If the check reports different copies of `arcane_ui`, compare the resolved versions and dependency overrides in `app`, `web` and `native`. Align them and run dependency resolution in all three directories.

## Profile a desktop or phone

Run `arcane profile macos` on a Mac or replace `macos` with a connected desktop or physical phone ID. Flutter profile mode requires a real device for mobile measurements. The command rejects simulators and emulators.

Find each run's `profile.json` under `native/build/arcane_profiles/`. Compare the scrolling and animation results separately. The report includes frame intervals, build and raster times, and counts above a 16.67 ms budget. A 95th-percentile interval over budget means the slower frames are missing that cadence. Repeat on the same device with the app in the foreground before comparing two implementations.

## Build for distribution

Pass one or more targets to `arcane build`. The CLI checks the project first, then builds in the order you specify. For example, `arcane build web android` runs the web build before creating the APK.

| Target | Output and requirements |
| --- | --- |
| `web` | Deploy the full `web/build/jaspr/` directory, including client scripts and fonts. |
| `android` | Install the Android toolchain. The default preview APK uses a debug key unless release signing is configured. |
| `ios` | Build on macOS with Xcode. The CLI passes `--no-codesign`. Sign the app separately for distribution. |
| `macos` | Build on macOS. The CLI checks the resulting bundle with `codesign`. |
| `windows` or `linux` | Build on the matching desktop OS with the Flutter desktop toolchain. |

For a production Android build, set `ARCANE_ANDROID_SIGNING=release` and point `ARCANE_ANDROID_KEY_PROPERTIES` at a private signing properties file. Keep keys and passwords out of the repository.

If a web build reports missing scripts, move `web/build/jaspr` and `web/.dart_tool/build` aside and rebuild. Check that the new output includes `index.html`, `main.client.dart.js` and the Lucide font before uploading it.

## Migrate from Arcane Jaspr

Begin on a clean branch of the existing project. Resolve both `arcane_jaspr` and `arcane_ui` in the package being migrated. Select a directory of portable widgets so the analyzer sees imports, exports, parts and their consumers together.

```sh
arcane migrate lib/widgets
```

Review the proposed Dart source and any unsupported arguments. Keep browser-specific styling and integrations in the web host. Once the proposal looks right, write the changes and inspect the diff.

```sh
arcane migrate lib/widgets --write
git diff -- lib/widgets
```

Move the converted widgets into the generated shared app and run `arcane check`. Compare a representative screen in both hosts before converting the next group. The separate `arcane inventory` command requires a resolved Arcane Jaspr framework checkout and is intended for maintainers.
