// Warns about the project setup; a warning never changes the exit code:
// - toolchain: the Flutter and Dart rows of the Verified toolchain table in
//   doc/spec/tech-stack.md name the versions of the Flutter SDK this check
//   runs on. `.fvmrc` tracks `stable`, so a new release must show up without
//   failing every run;
// - store-login: config/prod.json does not enable Google sign-in without
//   Apple sign-in, which App Store Review Guideline 4.8 requires on iOS
//   (doc/guide/store-release.md, iOS). It warns while a project has no Apple
//   Developer Program membership, as a reminder;
// - stray-claude: no `.claude` folder exists below the repository root other
//   than the root's own. Claude Code can leave one in a subfolder; git skips it
//   while it is empty, so only a local run shows it (doc/guide/agent.md, Agent
//   sandbox).
// Add new warnings here with a unit test.
//
// Usage: fvm dart run tool/check_setup.dart
// Exit codes: 0, or 2 for an argument. Warnings are printed as
// `warning: ...`, or as GitHub annotations when GITHUB_ACTIONS is `true`.
import 'dart:convert';
import 'dart:io';

import 'src/project.dart';

const _techStackPath = 'doc/spec/tech-stack.md';
const _toolchainHeading = 'Verified toolchain';
const _prodConfigPath = 'config/prod.json';
const _claudeFolder = '.claude';

/// Folders that hold no project files, so the stray-claude rule skips them.
const _skippedFolders = {'.git', '.dart_tool', 'build', 'Pods', '.gradle'};

final _heading = RegExp(r'^#{1,6} +(.*?)(?: +#+)? *$');
final _anyHeading = RegExp(r'^#{1,6} ');
final _newline = RegExp(r'\r?\n');
final _headingNumber = RegExp(r'^\d+\. +');
final _hashes = RegExp(r'^#+');
final _toolchainRow = RegExp(r'^\| *(Flutter|Dart) *\| *([^|]*?) *\|');

/// The versions of a Flutter SDK and of its Dart.
typedef SdkVersions = ({String flutter, String dart});

/// The toolchain rule: compares the Flutter and Dart rows of the Verified
/// toolchain section in [techStack] (the content of doc/spec/tech-stack.md)
/// with [sdk], the SDK this check runs on, or null when it is unknown. The
/// result holds warnings, not violations.
List<Violation> checkToolchain(String techStack, SdkVersions? sdk) {
  final lines = techStack.split(_newline);
  final start = lines.indexWhere(_isToolchainHeading);
  if (start == -1) {
    return [
      const Violation(
        _techStackPath,
        1,
        'toolchain: no "$_toolchainHeading" section',
      ),
    ];
  }
  if (sdk == null) {
    return [
      Violation(
        _techStackPath,
        start + 1,
        'toolchain: the Flutter version of this run is unknown '
        '(no bin/cache/flutter.version.json next to its Dart SDK)',
      ),
    ];
  }

  // The section ends at the next heading of the same or a higher level, as in
  // doc/agent-reading.md.
  final level = _headingLevel(lines[start]);
  final rows = <String, ({int line, String version})>{};
  for (var i = start + 1; i < lines.length; i++) {
    if (_anyHeading.hasMatch(lines[i]) && _headingLevel(lines[i]) <= level) {
      break;
    }
    if (_toolchainRow.firstMatch(lines[i]) case final match?) {
      rows.putIfAbsent(match[1]!, () => (line: i + 1, version: match[2]!));
    }
  }
  final warnings = <Violation>[];
  for (final (tool, used) in [('Flutter', sdk.flutter), ('Dart', sdk.dart)]) {
    final row = rows[tool];
    if (row == null) {
      warnings.add(
        Violation(_techStackPath, start + 1, 'toolchain: no $tool row'),
      );
    } else if (row.version != used) {
      warnings.add(
        Violation(
          _techStackPath,
          row.line,
          'toolchain: the table lists $tool ${row.version}, this run uses '
          '$used: run the Verification on it and update the table',
        ),
      );
    }
  }
  return warnings;
}

/// The store-login rule: warns when [prodConfig] (the content of
/// config/prod.json) sets `AUTH_GOOGLE_ENABLED` to true and
/// `AUTH_APPLE_ENABLED` to anything else. A file that is not a JSON object
/// gives no warning: the build reports it.
List<Violation> checkStoreLogin(String prodConfig) {
  final Object? json;
  try {
    json = jsonDecode(prodConfig);
  } on FormatException {
    return const [];
  }
  if (json is! Map<String, Object?>) return const [];
  if (json['AUTH_GOOGLE_ENABLED'] != true ||
      json['AUTH_APPLE_ENABLED'] == true) {
    return const [];
  }
  final line = prodConfig
      .split(_newline)
      .indexWhere((text) => text.contains('"AUTH_GOOGLE_ENABLED"'));
  return [
    Violation(
      _prodConfigPath,
      line + 1,
      'store-login: Google sign-in is on and Apple sign-in is off; App Store '
      'review rejects such an iOS build (Guideline 4.8): enable Apple before '
      'a store release (doc/guide/store-release.md, iOS)',
    ),
  ];
}

/// The stray-claude rule: warns about every `.claude` folder below [root]
/// other than the root's own, without looking inside the folders of
/// [_skippedFolders] or inside a `.claude` folder.
List<Violation> checkStrayClaude(Directory root) {
  final prefixLength = root.path.length + 1;
  final warnings = <Violation>[];
  void visit(Directory folder) {
    for (final entry in folder.listSync(followLinks: false)) {
      if (entry is! Directory) continue;
      final name = entry.path.split(Platform.pathSeparator).last;
      if (_skippedFolders.contains(name)) continue;
      if (name != _claudeFolder) {
        visit(entry);
      } else if (folder.path != root.path) {
        warnings.add(
          Violation(
            entry.path.substring(prefixLength),
            1,
            'stray-claude: a $_claudeFolder folder below the repository root; '
            'only the root one belongs to the project: delete it',
          ),
        );
      }
    }
  }

  visit(root);
  warnings.sort((a, b) => a.path.compareTo(b.path));
  return warnings;
}

/// The versions of the Flutter SDK whose Dart runs this check:
/// `<flutter>/bin/cache/dart-sdk/bin/dart` reads
/// `<flutter>/bin/cache/flutter.version.json`. [dartExecutable] defaults to
/// the running Dart. Returns null when the file is missing or malformed.
SdkVersions? readSdkVersions({String? dartExecutable}) {
  final dartBin = File(dartExecutable ?? Platform.resolvedExecutable).parent;
  final file = File('${dartBin.parent.parent.path}/flutter.version.json');
  try {
    final Object? json = jsonDecode(file.readAsStringSync());
    if (json case {
      'frameworkVersion': final String flutter,
      'dartSdkVersion': final String dart,
    }) {
      return (flutter: flutter, dart: dart);
    }
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  }
  return null;
}

/// Writes the warnings for [root] to [out] and returns the exit code, 0.
/// [readSdk] gives the SDK versions for the toolchain rule; with
/// [githubActions], warnings are written as GitHub annotations.
int run(
  Directory root,
  StringSink out, {
  SdkVersions? Function() readSdk = readSdkVersions,
  bool githubActions = false,
}) {
  final warnings = [
    ..._toolchainWarnings(root, readSdk),
    ..._storeLoginWarnings(root),
    ...checkStrayClaude(root),
  ];
  for (final warning in warnings) {
    out.writeln(
      githubActions
          ? '::warning file=${warning.path},line=${warning.line}::'
                '${_escapeAnnotation(warning.rule)}'
          : 'warning: $warning',
    );
  }
  if (warnings.isEmpty) out.writeln('No setup warnings.');
  return 0;
}

void main(List<String> args) {
  if (args.isNotEmpty) {
    stderr.writeln('usage: dart run tool/check_setup.dart');
    exitCode = 2;
    return;
  }
  exitCode = run(
    Directory.current,
    stdout,
    githubActions: Platform.environment['GITHUB_ACTIONS'] == 'true',
  );
}

List<Violation> _toolchainWarnings(
  Directory root,
  SdkVersions? Function() readSdk,
) {
  final file = File('${root.path}/$_techStackPath');
  // A project without the file has no table to compare.
  if (!file.existsSync()) return const [];
  return checkToolchain(file.readAsStringSync(), readSdk());
}

List<Violation> _storeLoginWarnings(Directory root) {
  final file = File('${root.path}/$_prodConfigPath');
  // A project without the file has no flags to compare.
  if (!file.existsSync()) return const [];
  return checkStoreLogin(file.readAsStringSync());
}

/// The number of `#` of a heading [line].
int _headingLevel(String line) =>
    line.length - line.replaceFirst(_hashes, '').length;

/// Escapes a GitHub workflow command message, so it stays one annotation.
String _escapeAnnotation(String message) => message
    .replaceAll('%', '%25')
    .replaceAll('\r', '%0D')
    .replaceAll('\n', '%0A');

bool _isToolchainHeading(String line) {
  final match = _heading.firstMatch(line);
  return match != null &&
      match[1]!.replaceFirst(_headingNumber, '') == _toolchainHeading;
}
