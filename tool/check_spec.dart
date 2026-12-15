// Checks the spec conventions from doc/workflow.md (Requirements, Screens,
// Links). Every violation starts with the name of its rule:
// - format: a requirement is `- **<PREFIX>-<n>** <sentence>`; every item
//   nested in it is a scenario `  - **<PREFIX>-<n>.<m>** <text>` with the ID
//   of that requirement; n and m are 1 or more without leading zeros;
// - prefix: one prefix per behavior file, no prefix in two files, SCR is
//   reserved for screens;
// - scenario: every requirement has a nested scenario; its text starts with
//   WHEN or GIVEN and has a THEN, after the WHEN when it has one;
// - screen: a screen is `### SCR-<n> <title>` with a `Design:` line;
// - duplicate: no ID, scenario IDs included, is defined twice;
// - retired: each behavior file ends with one `Retired:` line (`none`, or IDs
//   of its prefix, SCR, or a prefix that no behavior file uses any more), and a
//   retired ID is not defined; a retired requirement retires its scenarios, and
//   a retired scenario ID of a current prefix needs its requirement defined;
// - gap: per prefix and for SCR, defined plus retired IDs are exactly 1..max,
//   and so are the scenario numbers of each requirement, so a removed
//   requirement or scenario cannot free its number;
// - removed (only with --base): every ID defined in the base revision,
//   scenario IDs included, is still defined or retired, and every ID retired
//   there is still retired, so removing the highest ID cannot free its number
//   either; a prefix that no behavior file uses any more is skipped;
// - test count (only with --base): no scenario defined now is named by fewer
//   tests in test/ than in the base revision (counted as for coverage: string
//   literals that start with an ID list), unless a record (below) names its
//   ID, so a test is never removed silently;
// - tests commit (only with --base): no file of a commit with the trailer
//   `Change-step: tests` since the base has changed since in a commit of the
//   branch (not one that the base has, such as another pull request merged
//   into it) or in the working tree, unless a record names its path, so a
//   test is never fitted to the code;
// - reference: every ID mention names a defined requirement, scenario or
//   screen; a retired ID appears only on a Retired line;
// - test name: a test or group name that starts with an ID has the form
//   `<scenario ID>: <behavior>` or `<scenario ID>, <scenario ID>: <behavior>`;
//   a requirement ID without a scenario number is rejected;
// - coverage: every scenario starts a test or group name in test/ (alone or
//   in an ID list), or it or its requirement is on the Manual line of its file;
// - manual: at most one `Manual: <IDs>` line per behavior file, right before
//   the Retired line, with defined requirement or scenario IDs of its prefix,
//   each listed once, a scenario not next to its requirement, and without a
//   test named by it (for a requirement: by any of its scenarios);
// - decision: every `.md` in doc/decision/ is `_template.md` or
//   `ADR-<nnn>-<slug>.md` directly in it; its first line is
//   `# <ID>: <text>` with the ID of its file name; no ID is in two files;
// - link: relative Markdown links point to an existing file and heading;
// - devices: doc/spec/product.md has one Devices table (tool/src/devices.dart),
//   and project.pbxproj, Info.plist, the main AndroidManifest.xml and the
//   code of lib/ set the devices and orientations as doc/guide/setup.md,
//   Devices and orientations says. It runs when product.md is in the scan;
// - pin: `.fvmrc` exists, names an exact Flutter release
//   (`<major>.<minor>.<patch>`) and has no key but those of `_fvmrcKeys`, so
//   none chooses another Flutter version or source; when
//   doc/spec/tech-stack.md is in the scan, the release is the version of the
//   Flutter row of its Verified toolchain table (doc/spec/security.md,
//   Dependencies and CI). A project scan always runs it.
// The warnings about the project setup are in tool/check_setup.dart.
//
// Prefixes are read from doc/spec/behavior, so nothing here names an area.
// Limitation: once no behavior file uses a prefix, mentions of it are not
// recognized (doc/guide/new-project.md, Replace the spec).
// Add new rules here with a unit test.
//
// A record is the "Test changes" section of a change plan in doc/change/ (also
// of one deleted since the base, as it was before its deletion), or a
// `Test-change:` trailer of a commit since the base (doc/workflow.md,
// Changes).
//
// Usage: fvm dart run tool/check_spec.dart [--base <rev>]
// With --base, git gives the behavior files of <rev>, the lines of its test
// files that may hold a test name, the commits since <rev> and the change
// plans they deleted. Exit codes: 0 clean, 1 violations, 2 usage or git
// error.
import 'dart:convert';
import 'dart:io';

import 'dart_source.dart';
import 'review_diff.dart' show isNeverRead;
import 'src/devices.dart';
import 'src/project.dart' show Violation, lineOf;
import 'src/toolchain.dart';

const _behaviorDir = 'doc/spec/behavior/';
const _screenPrefix = 'SCR';
const _decisionDir = 'doc/decision/';
const _decisionTemplate = 'doc/decision/_template.md';
const _changeDir = 'doc/change/';
const _changePlanName = 'change-plan.md';
const _recordHint =
    'record why under "Test changes" in change-plan.md, or in a '
    'Test-change: trailer (doc/workflow.md, Changes)';

/// These files contain made-up IDs on purpose.
const _ownFiles = {
  'tool/check_spec.dart',
  'test/tool/check_spec_test.dart',
  'tool/red_first.dart',
  'test/tool/red_first_test.dart',
};
const _dartDirs = ['lib/', 'test/', 'tool/'];
const _generatedSuffixes = [
  '.g.dart',
  '.freezed.dart',
  '.gr.dart',
  '.config.dart',
  '.mocks.dart',
];
const _generatedDirs = ['lib/l10n/gen/'];

/// The platform files that set the devices and orientations.
const xcodeProjectPath = 'ios/Runner.xcodeproj/project.pbxproj';
const infoPlistPath = 'ios/Runner/Info.plist';
const androidManifestPath = 'android/app/src/main/AndroidManifest.xml';
const _iphoneKey = 'UISupportedInterfaceOrientations';
const _ipadKey = 'UISupportedInterfaceOrientations~ipad';

/// The file of the pin rule.
const _fvmrcPath = '.fvmrc';
const _pinDocs = '(doc/spec/security.md, Dependencies and CI)';

/// The keys `.fvmrc` may have: the version, and FVM settings that change only
/// the editor, git ignore, Melos and pub get steps, never the SDK or where it
/// comes from (FVM docs, Configuration, checked 2026-12-15).
const _fvmrcKeys = {
  'flutter',
  'updateVscodeSettings',
  'updateGitIgnore',
  'updateMelosSettings',
  'runPubGetOnSdkChanges',
};

final _requirement = RegExp(r'^- \*\*([A-Z]+)-(\d+)\*\* \S');

/// A list item whose bold text starts like an ID (`**FAV2**`, `**fav-2**`,
/// `**FAV-2**` without a sentence). Other bold items, such as dialogs, pass.
final _idLikeItem = RegExp(r'^- \*\*[A-Za-z]+-?\d');
final _screen = RegExp(r'^### SCR-(\d+) \S');
final _screenHeading = RegExp(r'^#+ +SCR-');
final _heading = RegExp(r'^#{1,6} +(.*?)(?: +#+)? *$');
final _anyHeading = RegExp(r'^#{1,6} ');
final _retiredLine = RegExp(r'^Retired:');
final _retiredValue = RegExp(r'^Retired: (\S.*)$');
final _manualLine = RegExp(r'^Manual:');
final _manualValue = RegExp(r'^Manual: (\S.*)$');

/// A requirement, scenario or screen ID; group 3 is the scenario number.
final _idToken = RegExp(r'^([A-Z]+)-([1-9]\d*)(?:\.([1-9]\d*))?$');
final _scenarioItem = RegExp(r'^  - (.*)$');

/// The text of a scenario item: its ID in bold, then the scenario.
final _scenarioId = RegExp(r'^\*\*([A-Z]+)-(\d+)\.(\d+)\*\* +(\S.*)$');
final _continuation = RegExp(r'^    \S');
final _designLine = RegExp(r'^(?:- )?Design: \S');
final _when = RegExp(r'\bWHEN\b');
final _then = RegExp(r'\bTHEN\b');
final _fence = RegExp(r'^ *(?:```|~~~)');
final _inlineCode = RegExp(r'`[^`]*`');

/// `ADR-001-<slug>.md` in `doc/decision/`; the number has three digits and is
/// not 000. Group 1 is the ID.
final _projectDecision = RegExp(
  r'^doc/decision/(ADR-(?!000)\d{3})-[a-z0-9]+(?:-[a-z0-9]+)*\.md$',
);
final _link = RegExp(r'\[[^\]]*\]\(([^)\s]+)(?: +"[^"]*")?\)');

/// Also splits CRLF files, as a Windows checkout may have them.
final _newline = RegExp(r'\r?\n');
final _scheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:');
final _headingLink = RegExp(r'\[([^\]]*)\]\([^)]*\)');
final _slugDrop = RegExp(r'[^\p{L}\p{N}\p{M}\- _]', unicode: true);
final _hashes = RegExp(r'^#+');

/// The change plan of a change folder; the template is not one.
final _changePlan = RegExp(r'^doc/change/(?!_template/)[^/]+/change-plan\.md$');
final _whitespace = RegExp(r'\s+');
final _deviceFamily = RegExp(r'TARGETED_DEVICE_FAMILY\s*=\s*"?([^";]*)"?\s*;');
final _plistArray = RegExp(
  r'<key>([^<]+)</key>\s*<array>(.*?)</array>',
  dotAll: true,
);
final _plistString = RegExp(r'<string>([^<]*)</string>');
final _screenOrientation = RegExp(r'android:screenOrientation\s*=\s*"([^"]*)"');
final _preferredOrientations = RegExp(r'\bsetPreferredOrientations\b');
final _exactRelease = RegExp(r'^\d+\.\d+\.\d+$');

/// Separates the names in git output: NUL with `-z`, and the line breaks
/// that `log` adds between commits.
final _nameSeparator = RegExp('[\\x00\\n]');

/// Whether the project scan reads the file at [path] (relative to the root).
/// Never-read files (`isNeverRead` in tool/review_diff.dart) are never read.
bool isChecked(String path) {
  if (isNeverRead(path)) return false;
  if (path == 'README.md' || path == 'CLAUDE.md') return true;
  if (path.startsWith('doc/')) {
    return path.endsWith('.md') && !path.startsWith('doc/change/');
  }
  if (!path.endsWith('.dart') || !_dartDirs.any(path.startsWith)) return false;
  if (_ownFiles.contains(path)) return false;
  return !_generatedSuffixes.any(path.endsWith) &&
      !_generatedDirs.any(path.startsWith);
}

/// A git command failed, or the base revision is not usable.
class GitException implements Exception {
  const GitException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Checks [files] (path to content) as one project. [exists] and [read]
/// resolve link targets that are not in [files]; by default only [files] and
/// their folders exist. With [baseFiles] (the files of a base revision named
/// [baseName]: behavior files, and test files or the lines of them that may
/// hold a test name), the removed and test count rules also run.
/// [testRecords] are the texts of the records; [testsCommitChanges] maps each
/// file of a tests commit changed since to that commit. [platformFiles] maps
/// each platform file of the devices rule that exists to its content. With
/// [readFvmrc], which gives the content of `.fvmrc` or null when it does not
/// exist, the pin rule runs.
List<Violation> checkFiles(
  Map<String, String> files, {
  Map<String, String> platformFiles = const {},
  String? Function()? readFvmrc,
  bool Function(String path)? exists,
  String? Function(String path)? read,
  Map<String, String>? baseFiles,
  String baseName = 'the base',
  List<String> testRecords = const [],
  Map<String, String> testsCommitChanges = const {},
}) {
  exists ??= (path) =>
      path.isEmpty ||
      files.containsKey(path) ||
      files.keys.any((key) => key.startsWith('$path/'));
  read ??= (path) => files[path];

  final violations = <Violation>[];
  final behaviors = _parseBehaviors(files, violations);
  final spec = _checkIds(behaviors, violations);
  final tested = _testedIds(files, spec);
  _checkManual(behaviors, spec, tested, violations);
  _checkCoverage(behaviors, tested, violations);
  _checkDecisions(files, violations);
  if (baseFiles != null) {
    // Only the IDs of the base matter; its own violations are not reported.
    final base = _parseBehaviors(baseFiles, []);
    _checkRemoved(base, behaviors, spec, baseName, violations);
    _checkTestCounts(baseFiles, files, spec, baseName, testRecords, violations);
  }
  _checkTestsCommit(testsCommitChanges, testRecords, violations);
  if (files[productPath] case final product?) {
    _checkDevices(product, files, platformFiles, violations);
  }
  if (readFvmrc != null) {
    _checkPin(readFvmrc(), files[techStackPath], violations);
  }

  for (final MapEntry(key: path, value: content) in files.entries) {
    _checkReferences(path, content, spec, violations);
    if (path.endsWith('.md')) {
      _checkLinks(path, content, exists, read, violations);
    }
  }

  return violations..sort(
    (a, b) =>
        a.path == b.path ? a.line.compareTo(b.line) : a.path.compareTo(b.path),
  );
}

/// Checks the docs, README.md, CLAUDE.md and Dart code in [root]; with
/// [revision], also against that git revision and the commits since. Throws
/// [GitException] when the revision cannot be read.
List<Violation> checkProject(Directory root, {String? revision}) {
  final history = revision == null ? null : readBaseHistory(root, revision);
  final base = root.path;
  final files = <String, String>{};
  for (final path in ['README.md', 'CLAUDE.md']) {
    final file = File('$base/$path');
    if (file.existsSync()) files[path] = file.readAsStringSync();
  }
  for (final dir in ['doc', 'lib', 'test', 'tool']) {
    final directory = Directory('$base/$dir');
    if (!directory.existsSync()) continue;
    for (final entity in directory.listSync(recursive: true)) {
      if (entity is! File) continue;
      final path = entity.path.substring(base.length + 1);
      if (isChecked(path)) files[path] = entity.readAsStringSync();
    }
  }
  return checkFiles(
    files,
    platformFiles: {
      for (final path in [xcodeProjectPath, infoPlistPath, androidManifestPath])
        if (File('$base/$path') case final file when file.existsSync())
          path: file.readAsStringSync(),
    },
    readFvmrc: () => switch (File('$base/$_fvmrcPath')) {
      final file when file.existsSync() => file.readAsStringSync(),
      _ => null,
    },
    baseFiles: history?.files,
    baseName: revision ?? 'the base',
    testRecords: history?.records ?? const [],
    testsCommitChanges: history?.testsCommitChanges ?? const {},
    exists: (path) =>
        FileSystemEntity.typeSync('$base/$path') !=
        FileSystemEntityType.notFound,
    read: (path) {
      if (isNeverRead(path)) return null;
      final file = File('$base/$path');
      return file.existsSync() ? file.readAsStringSync() : null;
    },
  );
}

/// Runs git in the repository at [root].
class Git {
  const Git(this.root);

  final Directory root;

  /// The output of `git <args>`. Throws [GitException] when git cannot run or
  /// exits with a code that is not in [okCodes].
  String run(List<String> args, {Set<int> okCodes = const {0}}) {
    final ProcessResult result;
    try {
      result = Process.runSync(
        'git',
        args,
        workingDirectory: root.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
    } on ProcessException catch (error) {
      throw GitException('could not run git: ${error.message}');
    }
    if (!okCodes.contains(result.exitCode)) {
      throw GitException(
        'git ${args.first}: ${(result.stderr as String).trim()}',
      );
    }
    return result.stdout as String;
  }

  /// The commit that [revision] names.
  String commit(String revision) {
    if (revision.isEmpty || revision.startsWith('-')) {
      throw GitException('not a revision: "$revision"');
    }
    return run([
      'rev-parse',
      '--verify',
      '--end-of-options',
      '$revision^{commit}',
    ]).trim();
  }

  /// The paths of the files under [folder] in [commit].
  List<String> files(String commit, String folder) => _nonEmpty(
    run(['ls-tree', '-r', '-z', '--name-only', commit, '--', folder]),
  );

  /// The content of [path] in [commit].
  String show(String commit, String path) => run(['show', '$commit:$path']);

  /// The values of the trailer [key] in the commits since [base].
  List<String> trailers(String base, String key) => _nonEmpty(
    run([
      'log',
      '--format=%(trailers:key=$key,valueonly,separator=%x00)%x00',
      '$base..HEAD',
    ]),
  );

  /// The commits since [base] with the trailer `Change-step: tests`, oldest
  /// first.
  List<String> testsCommits(String base) => [
    for (final line in run([
      'log',
      '--reverse',
      '--format=%H%x09%(trailers:key=Change-step,valueonly,separator=%x2C)',
      '$base..HEAD',
    ]).split('\n'))
      if (line.split('\t') case [final sha, final steps]
          when steps.split(',').map((step) => step.trim()).contains('tests'))
        sha,
  ];

  /// The files that changed between [commit] and the working tree. A moved
  /// file is listed at its old and its new path.
  List<String> changedSince(String commit, {List<String> paths = const []}) =>
      _nonEmpty(
        run([
          'diff',
          '--name-only',
          '--no-renames',
          '-z',
          commit,
          '--',
          ...paths,
        ]),
      );

  /// The files among [paths] that a commit after [commit] and not in [base]
  /// changed, merges left out, or that differ in the working tree.
  List<String> changedOnBranch(
    String commit,
    String base, {
    required List<String> paths,
  }) => {
    ..._nonEmpty(
      run([
        'log',
        '--no-merges',
        '--format=',
        '--name-only',
        '-z',
        '$commit..HEAD',
        '^$base',
        '--',
        ...paths,
      ]),
      _nameSeparator,
    ),
    ..._nonEmpty(run(['diff', '--name-only', '-z', 'HEAD', '--', ...paths])),
  }.toList();

  static List<String> _nonEmpty(String output, [Pattern separator = '\x00']) =>
      [
        for (final part in output.split(separator))
          if (part.trim().isNotEmpty) part.trim(),
      ];
}

/// What `--base` reads through git: [files] holds the behavior files of the
/// base and the lines of its test files that may hold a test name; [records]
/// the texts of the records; [testsCommitChanges] each file of a tests commit
/// changed since, with that commit.
typedef BaseHistory = ({
  Map<String, String> files,
  List<String> records,
  Map<String, String> testsCommitChanges,
});

/// Reads the [BaseHistory] of the revision [base] in the repository at
/// [root]. Throws [GitException].
BaseHistory readBaseHistory(Directory root, String base) {
  final git = Git(root);
  final sha = git.commit(base);
  final files = {
    for (final path in git.files(sha, _behaviorDir).where(_isBehaviorFile))
      path: git.show(sha, path),
    ..._readTestNameLines(git, sha),
  };
  final records = [
    for (final plan in readChangePlans(root, sha))
      ?markdownSection(plan, 'Test changes'),
    ...git.trailers(sha, 'Test-change'),
  ];
  final changes = <String, String>{};
  for (final commit in git.testsCommits(sha)) {
    final tests = Git._nonEmpty(
      git.run([
        'diff-tree',
        '--no-commit-id',
        '--name-only',
        '-r',
        '-z',
        commit,
      ]),
    ).where((path) => path.startsWith('test/') && !isNeverRead(path)).toList();
    if (tests.isEmpty) continue;
    for (final path in git.changedOnBranch(commit, sha, paths: tests)) {
      changes.putIfAbsent(path, () => commit.substring(0, 7));
    }
  }
  return (files: files, records: records, testsCommitChanges: changes);
}

/// The change plans of the change folders in [root], and of the folders
/// deleted in the commits since [base], as they were before their deletion.
List<String> readChangePlans(Directory root, String base) {
  final plans = <String>[];
  final changeDir = Directory('${root.path}/$_changeDir');
  if (changeDir.existsSync()) {
    for (final folder in changeDir.listSync()) {
      final path =
          '${folder.path.substring(root.path.length + 1)}/'
          '$_changePlanName';
      final file = File('${root.path}/$path');
      if (_changePlan.hasMatch(path) && file.existsSync()) {
        plans.add(file.readAsStringSync());
      }
    }
  }
  final git = Git(root);
  // Without --full-history, git log follows only the base side of a merge
  // whose doc/change/ equals the base's, as on the merge commit CI checks.
  final log = git.run([
    'log',
    '--full-history',
    '--diff-filter=D',
    '--name-only',
    '--format=%x00%H',
    '$base..HEAD',
    '--',
    _changeDir,
  ]);
  for (final entry in log.split('\x00').skip(1)) {
    final lines = [
      for (final line in entry.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    for (final path in lines.skip(1).where(_changePlan.hasMatch)) {
      plans.add(git.show('${lines.first}^', path));
    }
  }
  return plans;
}

/// The text of the section of [markdown] whose heading is [heading], up to
/// the next heading of the same or a higher level, or null without one.
String? markdownSection(String markdown, String heading) {
  final lines = markdown.split(_newline);
  final start = lines.indexWhere(
    (line) => _heading.firstMatch(line)?[1] == heading,
  );
  if (start == -1) return null;
  final level = _headingLevel(lines[start]);
  final end = lines.indexWhere(
    (line) => _anyHeading.hasMatch(line) && _headingLevel(line) <= level,
    start + 1,
  );
  return lines.sublist(start + 1, end == -1 ? lines.length : end).join('\n');
}

/// Whether one of [records] names [token] (a scenario ID, a path or a test
/// name), with whitespace collapsed.
bool isRecorded(String token, List<String> records) {
  final pattern = RegExp(
    '(?<![\\w.-])${RegExp.escape(_collapse(token))}(?![\\w-]|\\.\\d)',
  );
  return records.any((record) => pattern.hasMatch(_collapse(record)));
}

String _collapse(String text) => text.replaceAll(_whitespace, ' ');

/// The lines of the test files of [commit] that may hold a test name.
Map<String, String> _readTestNameLines(Git git, String commit) {
  final paths = [
    for (final path in git.files(commit, 'test/'))
      if (_isTestFile(path) && isChecked(path)) path,
  ];
  if (paths.isEmpty) return const {};
  final lines = <String, List<String>>{};
  final output = git.run(
    [
      'grep',
      '-I',
      '-z',
      '-E',
      '-e',
      '[\'"][A-Z]+-[0-9]+\\.[0-9]+',
      commit,
      '--',
      ...paths,
    ],
    okCodes: const {0, 1},
  );
  for (final line in output.split('\n')) {
    final separator = line.indexOf('\x00');
    if (separator == -1) continue;
    final path = line.substring(commit.length + 1, separator);
    (lines[path] ??= []).add(line.substring(separator + 1));
  }
  return {
    for (final MapEntry(key: path, value: text) in lines.entries)
      path: text.join('\n'),
  };
}

/// Writes the report for [root] to [out] and returns the exit code.
int run(Directory root, StringSink out, {String? base}) {
  final List<Violation> violations;
  try {
    violations = checkProject(root, revision: base);
  } on GitException catch (error) {
    out.writeln('error: $error');
    return 2;
  }
  if (violations.isEmpty) {
    out.writeln('No spec violations.');
    return 0;
  }
  violations.forEach(out.writeln);
  out.writeln('${violations.length} spec violation(s).');
  return 1;
}

void main(List<String> args) {
  if (args case [] || ['--base', _]) {
    exitCode = run(Directory.current, stdout, base: args.elementAtOrNull(1));
  } else {
    stderr.writeln('usage: dart run tool/check_spec.dart [--base <rev>]');
    exitCode = 2;
  }
}

/// The number of `#` of a heading [line].
int _headingLevel(String line) =>
    line.length - line.replaceFirst(_hashes, '').length;

class _Id {
  _Id(this.prefix, this.digits, this.path, this.line, {this.scenario});

  final String prefix;
  final String digits;
  final String path;
  final int line;

  /// The digits of the scenario number of a scenario ID.
  final String? scenario;

  /// The [_idToken] match of [token], or null when it is not an ID.
  static _Id? parse(String token, String path, int line) {
    final match = _idToken.firstMatch(token);
    if (match == null) return null;
    return _Id(match[1]!, match[2]!, path, line, scenario: match[3]);
  }

  /// The requirement ID, also of a scenario ID.
  String get requirement => '$prefix-$digits';
  String get id => scenario == null ? requirement : '$requirement.$scenario';
  int get number => int.parse(digits);
  int get scenarioNumber => int.parse(scenario!);
  String get location => '$path:$line';
}

class _Behavior {
  _Behavior(this.path);

  final String path;
  final requirements = <_Id>[];
  final scenarios = <_Id>[];
  final screens = <_Id>[];
  final retired = <_Id>[];

  /// IDs on the `Manual:` lines.
  final manual = <_Id>[];

  /// 1-based line of the last `Retired:` line, if any.
  int? retiredLine;

  /// Lines already reported as malformed definitions; the reference rule
  /// skips them so that one mistake gives one violation.
  final malformed = <int>{};
}

class _Spec {
  _Spec(
    this.defined,
    this.scenarios,
    this.retired,
    this.prefixes,
    this.malformed,
  );

  /// Requirements and screens.
  final Map<String, _Id> defined;
  final Map<String, _Id> scenarios;

  /// IDs on the Retired lines, as written.
  final Set<String> retired;
  final Set<String> prefixes;

  /// `path:line` of malformed definitions.
  final Set<String> malformed;

  bool isDefined(String id) =>
      defined.containsKey(id) || scenarios.containsKey(id);

  /// Whether [id] is on a Retired line, or is a scenario of a retired
  /// requirement.
  bool isRetired(String id) =>
      retired.contains(id) || retired.contains(id.split('.').first);
}

List<_Behavior> _parseBehaviors(
  Map<String, String> files,
  List<Violation> out,
) => [
  for (final path in files.keys.toList()..sort())
    if (_isBehaviorFile(path)) _parseBehavior(path, files[path]!, out),
];

/// The removed rule: compares the behavior files of a base revision with the
/// current ones.
void _checkRemoved(
  List<_Behavior> base,
  List<_Behavior> behaviors,
  _Spec spec,
  String baseName,
  List<Violation> out,
) {
  Violation at(_Id id, String path, String rule) {
    final owner = id.prefix == _screenPrefix
        ? behaviors.where((behavior) => behavior.path == path).firstOrNull ??
              behaviors.firstOrNull
        : behaviors
              .where(
                (behavior) =>
                    behavior.requirements.firstOrNull?.prefix == id.prefix,
              )
              .firstOrNull;
    if (owner == null) return Violation(path, id.line, rule);
    return Violation(owner.path, owner.retiredLine ?? 1, rule);
  }

  final reported = <String>{};
  for (final behavior in base) {
    for (final id in [
      ...behavior.requirements,
      ...behavior.scenarios,
      ...behavior.screens,
    ]) {
      if (!_idToken.hasMatch(id.id) || !spec.prefixes.contains(id.prefix)) {
        continue;
      }
      if (spec.isDefined(id.id) || spec.isRetired(id.id)) continue;
      if (!reported.add(id.id)) continue;
      out.add(
        at(
          id,
          behavior.path,
          'removed: ${id.id} is defined in $baseName but neither defined nor '
          'retired; add it to the Retired line of its file',
        ),
      );
    }
    for (final id in behavior.retired) {
      if (!spec.prefixes.contains(id.prefix) || spec.isRetired(id.id)) {
        continue;
      }
      if (!reported.add(id.id)) continue;
      out.add(
        at(
          id,
          behavior.path,
          'removed: ${id.id} is retired in $baseName; a retired ID stays on '
          'the Retired line and is never reused',
        ),
      );
    }
  }
}

/// The test count rule.
void _checkTestCounts(
  Map<String, String> baseFiles,
  Map<String, String> files,
  _Spec spec,
  String baseName,
  List<String> records,
  List<Violation> out,
) {
  final patterns = _IdPatterns(spec);
  final before = _testCounts(baseFiles, patterns);
  final now = _testCounts(files, patterns);
  for (final MapEntry(key: id, value: count) in before.entries) {
    final scenario = spec.scenarios[id];
    final current = now[id] ?? 0;
    if (scenario == null || current >= count || isRecorded(id, records)) {
      continue;
    }
    out.add(
      Violation(
        scenario.path,
        scenario.line,
        'test count: $id is named by $current test(s) in test/ and by $count '
        'in $baseName; $_recordHint',
      ),
    );
  }
}

/// The number of test and group names in the test files of [files] that
/// name each ID, counted as [_testedIds] reads them.
Map<String, int> _testCounts(Map<String, String> files, _IdPatterns patterns) {
  final counts = <String, int>{};
  for (final MapEntry(key: path, value: content) in files.entries) {
    if (!_isTestFile(path)) continue;
    for (final line in content.split(_newline)) {
      for (final match in patterns.testName.allMatches(line)) {
        final list = patterns.idList.matchAsPrefix(line, match.start + 1);
        if (list == null) continue;
        for (final id in patterns.mention.allMatches(list[0]!)) {
          counts.update(id[0]!, (count) => count + 1, ifAbsent: () => 1);
        }
      }
    }
  }
  return counts;
}

/// The tests commit rule.
void _checkTestsCommit(
  Map<String, String> changes,
  List<String> records,
  List<Violation> out,
) {
  for (final MapEntry(key: path, value: commit) in changes.entries) {
    if (isRecorded(path, records)) continue;
    out.add(
      Violation(
        path,
        1,
        'tests commit: $path belongs to the tests commit $commit and changed '
        'since; $_recordHint',
      ),
    );
  }
}

/// The devices rule: the Devices table of [product] (the content of
/// product.md) is well formed, and [platformFiles] and the code of lib/ in
/// [files] match it.
void _checkDevices(
  String product,
  Map<String, String> files,
  Map<String, String> platformFiles,
  List<Violation> out,
) {
  void report(String path, int line, String rule) =>
      out.add(Violation(path, line, 'devices: $rule'));
  final (:devices, :errors) = readDevices(product);
  for (final (:line, :message) in errors) {
    report(productPath, line, message);
  }
  if (errors.isNotEmpty) return;
  const docs = '(doc/guide/setup.md, Devices and orientations)';
  final phone = devices['phone'];
  final tablet = devices['tablet'];

  if (platformFiles[xcodeProjectPath] case final project?) {
    final family = [if (phone != null) '1', if (tablet != null) '2'].join(',');
    final matches = _deviceFamily.allMatches(project).toList();
    if (matches.isEmpty) {
      report(
        xcodeProjectPath,
        1,
        'no TARGETED_DEVICE_FAMILY; set $family $docs',
      );
    }
    for (final match in matches) {
      if (match[1]!.trim() != family) {
        report(
          xcodeProjectPath,
          lineOf(project, match.start),
          'TARGETED_DEVICE_FAMILY is ${match[1]!.trim()}, the declared devices '
          'need $family $docs',
        );
      }
    }
  } else {
    report(xcodeProjectPath, 1, 'the file does not exist');
  }

  if (platformFiles[infoPlistPath] case final plist?) {
    final arrays = {
      for (final match in _plistArray.allMatches(plist))
        match[1]!: (
          line: lineOf(plist, match.start),
          values: {
            for (final value in _plistString.allMatches(match[2]!)) value[1]!,
          },
        ),
    };
    for (final (key, orientations, upsideDown) in [
      (_iphoneKey, phone, false),
      (_ipadKey, tablet, true),
    ]) {
      final expected = {
        for (final orientation in orientations ?? const <String>[])
          ...switch (orientation) {
            'portrait' => [
              'UIInterfaceOrientationPortrait',
              if (upsideDown) 'UIInterfaceOrientationPortraitUpsideDown',
            ],
            _ => [
              'UIInterfaceOrientationLandscapeLeft',
              'UIInterfaceOrientationLandscapeRight',
            ],
          },
      };
      final actual = arrays[key];
      if (actual == null && orientations != null) {
        report(infoPlistPath, 1, 'no $key; list ${expected.join(', ')} $docs');
      } else if (actual != null && orientations == null) {
        report(
          infoPlistPath,
          actual.line,
          '$key lists orientations of a device that is not declared $docs',
        );
      } else if (actual != null &&
          (actual.values.length != expected.length ||
              !actual.values.containsAll(expected))) {
        report(
          infoPlistPath,
          actual.line,
          '$key lists ${actual.values.join(', ')}; the declared orientations '
          'need ${expected.join(', ')} $docs',
        );
      }
    }
  } else {
    report(infoPlistPath, 1, 'the file does not exist');
  }

  if (platformFiles[androidManifestPath] case final manifest?) {
    final orientations = phone ?? tablet!;
    final locks = _screenOrientation.allMatches(manifest).toList();
    if (orientations.length == 1 &&
        (locks.length != 1 || locks.single[1] != orientations.single)) {
      report(
        androidManifestPath,
        locks.isEmpty ? 1 : lineOf(manifest, locks.first.start),
        'the activity needs android:screenOrientation="${orientations.single}" '
        '$docs',
      );
    } else if (orientations.length > 1) {
      for (final lock in locks) {
        report(
          androidManifestPath,
          lineOf(manifest, lock.start),
          'android:screenOrientation locks an orientation; the declared '
          'devices have both $docs',
        );
      }
    }
  } else {
    report(androidManifestPath, 1, 'the file does not exist');
  }

  for (final MapEntry(key: path, value: content) in files.entries) {
    if (!path.startsWith('lib/') || !path.endsWith('.dart')) continue;
    final code = DartSource(content).masked;
    for (final match in _preferredOrientations.allMatches(code)) {
      report(
        path,
        lineOf(content, match.start),
        'setPreferredOrientations sets orientations in code; the platform '
        'settings hold them $docs',
      );
    }
  }
}

/// The pin rule: [fvmrc] (the content of `.fvmrc`, or null when it does not
/// exist) names an exact Flutter release and has no key outside
/// [_fvmrcKeys]; with [techStack] (the content of doc/spec/tech-stack.md),
/// the release is the one of the Flutter row of its Verified toolchain table.
void _checkPin(String? fvmrc, String? techStack, List<Violation> out) {
  final pin = _readPin(fvmrc, out);
  if (pin != null && techStack != null) _comparePin(pin, techStack, out);
}

/// The exact release that [fvmrc] pins, with the line of its key, or null
/// after reporting to [out] why there is none; also reports every key outside
/// [_fvmrcKeys].
({String version, int line})? _readPin(String? fvmrc, List<Violation> out) {
  void report(int line, String rule) =>
      out.add(Violation(_fvmrcPath, line, 'pin: $rule $_pinDocs'));
  if (fvmrc == null) {
    report(1, 'no $_fvmrcPath; it names the Flutter version');
    return null;
  }
  // The first quoted occurrence of the key: a nested key or a string value of
  // the same name before it moves the line, never the verdict.
  int lineOfKey(String key) {
    final index = fvmrc.indexOf('"$key"');
    return index == -1 ? 1 : lineOf(fvmrc, index);
  }

  final Object? json;
  try {
    json = jsonDecode(fvmrc);
  } on FormatException {
    report(1, '$_fvmrcPath is not JSON; it names the Flutter version');
    return null;
  }
  if (json is Map<String, Object?>) {
    for (final key in json.keys.where((key) => !_fvmrcKeys.contains(key))) {
      report(
        lineOfKey(key),
        '$_fvmrcPath sets "$key", which is not one of '
        '${_fvmrcKeys.join(', ')}: another key may choose another Flutter '
        'version or source',
      );
    }
  }
  final version = switch (json) {
    {'flutter': final String version} => version,
    _ => null,
  };
  if (version == null) {
    report(1, '$_fvmrcPath has no "flutter" version');
    return null;
  }
  final line = lineOfKey('flutter');
  if (!_exactRelease.hasMatch(version)) {
    report(
      line,
      '$_fvmrcPath names Flutter "$version", not an exact release '
      '(<major>.<minor>.<patch>)',
    );
    return null;
  }
  return (version: version, line: line);
}

/// Reports to [out] when [pin] is not the version of the Flutter row of the
/// Verified toolchain table in [techStack].
void _comparePin(
  ({String version, int line}) pin,
  String techStack,
  List<Violation> out,
) {
  final (:version, :line) = pin;
  final (:heading, :rows) = readToolchain(techStack);
  if (heading == null) {
    out.add(
      const Violation(
        techStackPath,
        1,
        'pin: no "$toolchainHeading" section to compare $_fvmrcPath with',
      ),
    );
    return;
  }
  final row = rows['Flutter'];
  if (row == null) {
    out.add(
      Violation(
        techStackPath,
        heading,
        'pin: the $toolchainHeading table has no Flutter row',
      ),
    );
  } else if (row.version != version) {
    out.add(
      Violation(
        _fvmrcPath,
        line,
        'pin: $_fvmrcPath pins Flutter $version, the $toolchainHeading table '
        'of $techStackPath lists ${row.version}: move both in the same change '
        '(doc/guide/setup.md, FVM)',
      ),
    );
  }
}

bool _isBehaviorFile(String path) =>
    path.startsWith(_behaviorDir) &&
    path.endsWith('.md') &&
    !path.substring(_behaviorDir.length).contains('/');

_Behavior _parseBehavior(String path, String content, List<Violation> out) {
  final behavior = _Behavior(path);
  final lines = content.split(_newline);
  var inFence = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (_fence.hasMatch(line)) {
      inFence = !inFence;
      continue;
    }
    if (inFence) continue;

    final requirement = _requirement.firstMatch(line);
    if (requirement != null) {
      final id = _Id(requirement[1]!, requirement[2]!, path, i + 1);
      _checkNumber(id, out);
      behavior.requirements.add(id);
      _parseScenarios(behavior, id, lines, i, out);
    } else if (_idLikeItem.hasMatch(line)) {
      behavior.malformed.add(i + 1);
      // Its scenarios are not read, so their IDs are not reported either.
      for (var j = i + 1; j < lines.length; j++) {
        if (lines[j].trim().isNotEmpty && !lines[j].startsWith(' ')) break;
        behavior.malformed.add(j + 1);
      }
      out.add(
        Violation(
          path,
          i + 1,
          'format: a requirement is "- **<PREFIX>-<n>** <sentence>"',
        ),
      );
    } else if (_screen.firstMatch(line) case final screen?) {
      final id = _Id(_screenPrefix, screen[1]!, path, i + 1);
      _checkNumber(id, out);
      behavior.screens.add(id);
      if (!_hasDesign(lines, i)) {
        out.add(
          Violation(path, i + 1, 'screen: ${id.id} needs a Design: line'),
        );
      }
    } else if (_screenHeading.hasMatch(line)) {
      behavior.malformed.add(i + 1);
      out.add(
        Violation(path, i + 1, 'screen: a screen is "### SCR-<n> <title>"'),
      );
    }
  }
  _parseRetired(behavior, lines, out);
  _parseManual(behavior, lines, out);
  return behavior;
}

void _checkNumber(_Id id, List<Violation> out) {
  if (_idToken.hasMatch(id.id)) return;
  out.add(
    Violation(
      id.path,
      id.line,
      'format: ${id.id}: the number is 1 or more, without leading zeros',
    ),
  );
}

/// Reads the items nested in [requirement], defined at line [index] + 1:
/// rules format and scenario.
void _parseScenarios(
  _Behavior behavior,
  _Id requirement,
  List<String> lines,
  int index,
  List<Violation> out,
) {
  final path = behavior.path;
  final items = <({int line, String text})>[];
  for (var i = index + 1; i < lines.length; i++) {
    final line = lines[i];
    if (line.trim().isEmpty) continue;
    if (!line.startsWith(' ')) break;
    final item = _scenarioItem.firstMatch(line);
    if (item != null) {
      items.add((line: i + 1, text: item[1]!));
    } else if (_continuation.hasMatch(line) && items.isNotEmpty) {
      final last = items.removeLast();
      items.add((line: last.line, text: '${last.text} ${line.trim()}'));
    }
  }
  if (items.isEmpty) {
    out.add(
      Violation(
        path,
        requirement.line,
        'scenario: ${requirement.id} needs a nested scenario '
        '"**${requirement.id}.1** WHEN … THEN …"',
      ),
    );
    return;
  }

  for (final (:line, :text) in items) {
    final match = _scenarioId.firstMatch(text);
    if (match == null) {
      behavior.malformed.add(line);
      out.add(
        Violation(
          path,
          line,
          'format: a scenario is '
          '"  - **${requirement.id}.<n>** WHEN … THEN …"',
        ),
      );
      continue;
    }
    final id = _Id(match[1]!, match[2]!, path, line, scenario: match[3]);
    if (id.requirement != requirement.id) {
      behavior.malformed.add(line);
      out.add(
        Violation(
          path,
          line,
          'format: ${id.id} is not a scenario of ${requirement.id}',
        ),
      );
      continue;
    }
    _checkNumber(id, out);
    behavior.scenarios.add(id);
    if (!_isScenarioText(match[4]!)) {
      out.add(
        Violation(
          path,
          line,
          'scenario: ${id.id} starts with WHEN or GIVEN and has a THEN, '
          'after the WHEN when it has one',
        ),
      );
    }
  }
}

/// `WHEN … THEN …`, `GIVEN … WHEN … THEN …`, or `GIVEN … THEN …` for a
/// state without an event.
bool _isScenarioText(String text) {
  final isGiven = text.startsWith('GIVEN ');
  if (!isGiven && !text.startsWith('WHEN ')) return false;
  final then = _then.firstMatch(text);
  if (then == null) return false;
  final when = _when.firstMatch(text);
  return when == null ? isGiven : when.start < then.start;
}

bool _hasDesign(List<String> lines, int index) {
  for (var i = index + 1; i < lines.length; i++) {
    if (_anyHeading.hasMatch(lines[i])) return false;
    if (_designLine.hasMatch(lines[i].trim())) return true;
  }
  return false;
}

void _parseRetired(
  _Behavior behavior,
  List<String> lines,
  List<Violation> out,
) {
  final path = behavior.path;
  final retiredLines = [
    for (var i = 0; i < lines.length; i++)
      if (_retiredLine.hasMatch(lines[i])) i,
  ];
  final last = lines.lastIndexWhere((line) => line.trim().isNotEmpty);
  if (retiredLines.isEmpty) {
    out.add(
      Violation(
        path,
        last + 1,
        'retired: the file ends with "Retired: none" or "Retired: <IDs>"',
      ),
    );
    return;
  }
  for (final index in retiredLines.take(retiredLines.length - 1)) {
    out.add(Violation(path, index + 1, 'retired: one Retired line per file'));
  }
  final index = retiredLines.last;
  behavior.retiredLine = index + 1;
  if (index != last) {
    out.add(
      Violation(path, index + 1, 'retired: the Retired line is the last line'),
    );
  }

  final value = _retiredValue.firstMatch(lines[index])?[1]?.trim();
  if (value == null) {
    out.add(
      Violation(
        path,
        index + 1,
        'retired: "Retired: none" or "Retired: <IDs>"',
      ),
    );
    return;
  }
  if (value == 'none') return;
  for (final token in value.split(',').map((token) => token.trim())) {
    final id = _Id.parse(token, path, index + 1);
    if (id == null) {
      out.add(Violation(path, index + 1, 'retired: "$token" is not an ID'));
      continue;
    }
    behavior.retired.add(id);
  }
}

/// The parts of the manual rule that need only this file: count, position
/// and value of the `Manual:` lines. Runs after [_parseRetired].
void _parseManual(_Behavior behavior, List<String> lines, List<Violation> out) {
  final path = behavior.path;
  final manualLines = [
    for (var i = 0; i < lines.length; i++)
      if (_manualLine.hasMatch(lines[i])) i,
  ];
  for (final index in manualLines.skip(1)) {
    out.add(Violation(path, index + 1, 'manual: one Manual line per file'));
  }
  for (final index in manualLines) {
    final retiredLine = behavior.retiredLine;
    final next = lines.indexWhere((line) => line.trim().isNotEmpty, index + 1);
    if (retiredLine != null && next + 1 != retiredLine) {
      out.add(
        Violation(
          path,
          index + 1,
          'manual: the Manual line comes right before the Retired line',
        ),
      );
    }

    final value = _manualValue.firstMatch(lines[index])?[1]?.trim();
    if (value == null || value == 'none') {
      out.add(
        Violation(
          path,
          index + 1,
          'manual: "Manual: <IDs>"; omit the line when there are none',
        ),
      );
      continue;
    }
    for (final token in value.split(',').map((token) => token.trim())) {
      final id = _Id.parse(token, path, index + 1);
      if (id == null) {
        out.add(Violation(path, index + 1, 'manual: "$token" is not an ID'));
        continue;
      }
      behavior.manual.add(id);
    }
  }
}

/// The parts of the manual rule that need the whole spec and the tests.
void _checkManual(
  List<_Behavior> behaviors,
  _Spec spec,
  Map<String, String> tested,
  List<Violation> out,
) {
  /// The first test of [id], or of any scenario of the requirement [id].
  String? testOf(_Id id) {
    if (id.scenario != null) return tested[id.id];
    for (final scenario in spec.scenarios.values) {
      if (scenario.requirement != id.id) continue;
      if (tested[scenario.id] case final test?) return test;
    }
    return null;
  }

  for (final behavior in behaviors) {
    final prefix = behavior.requirements.firstOrNull?.prefix;
    final listed = {for (final id in behavior.manual) id.id};
    final seen = <String>{};
    for (final id in behavior.manual) {
      final String problem;
      if (id.prefix != prefix) {
        problem = 'does not belong to this file';
      } else if (!seen.add(id.id)) {
        problem = 'is listed twice';
      } else if (id.scenario != null && listed.contains(id.requirement)) {
        problem = 'is already covered by ${id.requirement} on this line';
      } else if (spec.isRetired(id.id)) {
        problem = 'is retired';
      } else if (!spec.isDefined(id.id)) {
        problem = 'is not defined';
      } else if (testOf(id) case final test?) {
        problem = 'has a test at $test; remove it from the Manual line';
      } else {
        continue;
      }
      out.add(Violation(id.path, id.line, 'manual: ${id.id} $problem'));
    }
  }
}

/// Rule coverage.
void _checkCoverage(
  List<_Behavior> behaviors,
  Map<String, String> tested,
  List<Violation> out,
) {
  final manual = {
    for (final behavior in behaviors)
      for (final id in behavior.manual) id.id,
  };
  for (final behavior in behaviors) {
    for (final id in behavior.scenarios) {
      if (!_idToken.hasMatch(id.id)) continue;
      if (tested.containsKey(id.id) ||
          manual.contains(id.id) ||
          manual.contains(id.requirement)) {
        continue;
      }
      out.add(
        Violation(
          id.path,
          id.line,
          'coverage: ${id.id} has no test named by it; add one '
          "('${id.id}: …') or put it or ${id.requirement} on the Manual line",
        ),
      );
    }
  }
}

/// Rule decision: the layout of `doc/decision/`.
void _checkDecisions(Map<String, String> files, List<Violation> out) {
  final seen = <String, String>{};
  for (final path in files.keys.toList()..sort()) {
    if (!path.startsWith(_decisionDir) || !path.endsWith('.md')) continue;
    if (path == _decisionTemplate) continue;
    final id = _projectDecision.firstMatch(path)?[1];
    if (id == null) {
      out.add(
        Violation(
          path,
          1,
          'decision: unexpected file; expected `_template.md` or '
          '`ADR-<nnn>-<slug>.md` in doc/decision/, with <nnn> of '
          'three digits (not 000) and a lowercase kebab-case <slug>',
        ),
      );
      continue;
    }
    final heading = files[path]!.split(_newline).first;
    if (!heading.startsWith('# $id: ') ||
        heading.substring(id.length + 4).trim().isEmpty) {
      out.add(
        Violation(
          path,
          1,
          'decision: the first line must be `# $id: <decision in a few '
          'words>`',
        ),
      );
    }
    final first = seen.putIfAbsent(id, () => path);
    if (first != path) {
      out.add(Violation(path, 1, 'decision: $id is already used by $first'));
    }
  }
}

/// The IDs that start a string literal in a test file, alone or in an ID
/// list, each with the `path:line` of its first test.
Map<String, String> _testedIds(Map<String, String> files, _Spec spec) {
  final patterns = _IdPatterns(spec);
  final tested = <String, String>{};
  for (final path in files.keys.toList()..sort()) {
    if (!_isTestFile(path)) continue;
    final lines = files[path]!.split(_newline);
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      for (final match in patterns.testName.allMatches(line)) {
        final list = patterns.idList.matchAsPrefix(line, match.start + 1);
        if (list == null) continue;
        for (final id in patterns.mention.allMatches(list[0]!)) {
          tested.putIfAbsent(id[0]!, () => '$path:${i + 1}');
        }
      }
    }
  }
  return tested;
}

bool _isTestFile(String path) =>
    path.startsWith('test/') && path.endsWith('.dart');

/// Patterns for the IDs of the prefixes in the spec.
class _IdPatterns {
  _IdPatterns(_Spec spec) {
    final id = '(?:${spec.prefixes.join('|')})-\\d+';
    final scenario = '$id\\.\\d+';
    mention = RegExp('\\b$id(?:\\.\\d+)?\\b');
    testName = RegExp('[\'"]($id(?:\\.\\d+)?)\\b');
    idList = RegExp('$scenario(?:, $scenario)*: ');
  }

  /// A requirement, scenario or screen ID anywhere in a line.
  late final RegExp mention;

  /// A string literal that starts with an ID.
  late final RegExp testName;

  /// The scenario ID list at the start of a test name, with its `: `.
  late final RegExp idList;
}

/// Rules that need all behavior files: prefix, duplicate, retired, gap.
_Spec _checkIds(List<_Behavior> behaviors, List<Violation> out) {
  final owners = <String, String>{};
  final defined = <String, _Id>{};
  final scenarios = <String, _Id>{};
  final retired = <String, _Id>{};
  // A Retired line may also hold IDs of a prefix that no file defines any
  // more: the old prefix of a renamed area.
  final currentPrefixes = {
    for (final behavior in behaviors)
      ?behavior.requirements.firstOrNull?.prefix,
  };

  for (final behavior in behaviors) {
    final prefix = behavior.requirements.firstOrNull?.prefix;
    for (final id in behavior.requirements) {
      if (id.prefix == _screenPrefix) {
        out.add(
          Violation(id.path, id.line, 'prefix: SCR is reserved for screens'),
        );
      } else if (id.prefix != prefix) {
        out.add(
          Violation(
            id.path,
            id.line,
            'prefix: this file uses $prefix; ${id.id} belongs in another file',
          ),
        );
      }
    }
    if (prefix != null && prefix != _screenPrefix) {
      final owner = owners[prefix];
      if (owner == null) {
        owners[prefix] = behavior.path;
      } else {
        final first = behavior.requirements.first;
        out.add(
          Violation(
            first.path,
            first.line,
            'prefix: $prefix is already used by $owner',
          ),
        );
      }
    }

    for (final id in [
      ...behavior.requirements,
      ...behavior.screens,
      ...behavior.scenarios,
    ]) {
      final ids = id.scenario == null ? defined : scenarios;
      final previous = ids[id.id];
      if (previous == null) {
        ids[id.id] = id;
      } else {
        out.add(
          Violation(
            id.path,
            id.line,
            'duplicate: ${id.id} is already defined at ${previous.location}',
          ),
        );
      }
    }

    for (final id in behavior.retired) {
      if (id.prefix != prefix &&
          id.prefix != _screenPrefix &&
          currentPrefixes.contains(id.prefix)) {
        out.add(
          Violation(
            id.path,
            id.line,
            'retired: ${id.id} does not belong to this file',
          ),
        );
      }
      retired.putIfAbsent(id.id, () => id);
    }
  }

  for (final id in retired.values) {
    final definition = defined[id.id] ?? scenarios[id.id];
    if (definition != null) {
      out.add(
        Violation(
          id.path,
          id.line,
          'retired: ${id.id} is retired but defined at ${definition.location}',
        ),
      );
    } else if (id.scenario != null &&
        currentPrefixes.contains(id.prefix) &&
        !defined.containsKey(id.requirement)) {
      out.add(
        Violation(
          id.path,
          id.line,
          'retired: ${id.id}: its requirement ${id.requirement} is not '
          'defined; a retired requirement retires its scenarios',
        ),
      );
    }
  }

  final byPrefix = <String, Map<int, _Id>>{};
  for (final id in [...defined.values, ...retired.values]) {
    if (id.scenario != null || !_idToken.hasMatch(id.id)) continue;
    (byPrefix[id.prefix] ??= {}).putIfAbsent(id.number, () => id);
  }
  for (final MapEntry(key: prefix, value: ids) in byPrefix.entries) {
    final numbers = ids.keys.toList()..sort();
    for (var n = 1; n < numbers.last; n++) {
      if (ids.containsKey(n)) continue;
      final next = ids[numbers.firstWhere((number) => number > n)]!;
      out.add(
        Violation(
          next.path,
          next.line,
          'gap: $prefix-$n is neither defined nor retired; a removed ID goes '
          'to the Retired line of its file',
        ),
      );
    }
  }

  final byRequirement = <String, Map<int, _Id>>{};
  for (final id in [...scenarios.values, ...retired.values]) {
    if (id.scenario == null || !_idToken.hasMatch(id.id)) continue;
    if (!defined.containsKey(id.requirement)) continue;
    (byRequirement[id.requirement] ??= {}).putIfAbsent(
      id.scenarioNumber,
      () => id,
    );
  }
  for (final MapEntry(key: requirement, value: ids) in byRequirement.entries) {
    final numbers = ids.keys.toList()..sort();
    for (var n = 1; n < numbers.last; n++) {
      if (ids.containsKey(n)) continue;
      final next = ids[numbers.firstWhere((number) => number > n)]!;
      out.add(
        Violation(
          next.path,
          next.line,
          'gap: $requirement.$n is neither defined nor retired; a removed '
          'scenario ID goes to the Retired line of its file',
        ),
      );
    }
  }

  return _Spec(
    defined,
    scenarios,
    retired.keys.toSet(),
    {...owners.keys, for (final id in retired.values) id.prefix, _screenPrefix},
    {
      for (final behavior in behaviors)
        for (final line in behavior.malformed) '${behavior.path}:$line',
    },
  );
}

/// Rules reference and test name. The `test name` rule checks the same
/// literals that [_testedIds] reads.
void _checkReferences(
  String path,
  String content,
  _Spec spec,
  List<Violation> out,
) {
  final _IdPatterns(:mention, :testName, :idList) = _IdPatterns(spec);
  final isBehavior = _isBehaviorFile(path);
  final isTest = _isTestFile(path);

  final lines = content.split(_newline);
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (spec.malformed.contains('$path:${i + 1}')) continue;
    // The manual rule reports the IDs of a Manual line.
    if (isBehavior && _manualLine.hasMatch(line)) continue;
    final onRetiredLine = isBehavior && _retiredLine.hasMatch(line);
    for (final match in mention.allMatches(line)) {
      final id = match[0]!;
      if (spec.isDefined(id)) continue;
      if (spec.isRetired(id)) {
        if (onRetiredLine) continue;
        out.add(Violation(path, i + 1, 'reference: $id is retired'));
      } else {
        out.add(
          Violation(
            path,
            i + 1,
            'reference: $id is not defined in doc/spec/behavior',
          ),
        );
      }
    }
    if (!isTest) continue;
    for (final match in testName.allMatches(line)) {
      if (line.startsWith(idList, match.start + 1)) continue;
      final id = match[1]!;
      out.add(
        Violation(
          path,
          i + 1,
          id.contains('.')
              ? 'test name: "$id" must be followed by ": " and the behavior '
                    "('FAV-2.1: guest sees no toggle'), or by more scenario "
                    "IDs ('FAV-1.1, FAV-2.1: …')"
              : 'test name: "$id" is not a scenario ID; name the scenarios '
                    "the test checks ('$id.1: …')",
        ),
      );
    }
  }
}

/// Rule link.
void _checkLinks(
  String path,
  String content,
  bool Function(String path) exists,
  String? Function(String path) read,
  List<Violation> out,
) {
  final lines = content.split(_newline);
  var inFence = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (_fence.hasMatch(line)) {
      inFence = !inFence;
      continue;
    }
    if (inFence) continue;
    for (final match in _link.allMatches(line.replaceAll(_inlineCode, ''))) {
      final target = match[1]!;
      if (_scheme.hasMatch(target)) continue;
      final hash = target.indexOf('#');
      final file = hash < 0 ? target : target.substring(0, hash);
      final anchor = hash < 0 ? '' : target.substring(hash + 1);

      final resolved = file.isEmpty ? path : _resolve(path, _decode(file));
      if (resolved == null || !exists(resolved)) {
        out.add(Violation(path, i + 1, 'link: $target does not exist'));
        continue;
      }
      if (anchor.isEmpty || !resolved.endsWith('.md')) continue;
      final targetContent = read(resolved);
      if (targetContent == null) continue;
      if (!_anchors(targetContent).contains(_decode(anchor).toLowerCase())) {
        out.add(
          Violation(path, i + 1, 'link: $resolved has no heading #$anchor'),
        );
      }
    }
  }
}

/// Resolves [target] against the folder of [from]; null when it leaves the
/// project.
String? _resolve(String from, String target) {
  final segments = target.startsWith('/')
      ? <String>[]
      : (from.split('/')..removeLast());
  for (final part in target.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (segments.isEmpty) return null;
      segments.removeLast();
    } else {
      segments.add(part);
    }
  }
  return segments.join('/');
}

String _decode(String text) {
  try {
    return Uri.decodeComponent(text);
  } on FormatException {
    return text;
  }
}

/// GitHub heading anchors of a Markdown file.
Set<String> _anchors(String content) {
  final counts = <String, int>{};
  final anchors = <String>{};
  var inFence = false;
  for (final line in content.split(_newline)) {
    if (_fence.hasMatch(line)) {
      inFence = !inFence;
      continue;
    }
    if (inFence) continue;
    final heading = _heading.firstMatch(line);
    if (heading == null) continue;
    final slug = heading[1]!
        .replaceAllMapped(_headingLink, (match) => match[1]!)
        .toLowerCase()
        .replaceAll(_slugDrop, '')
        .replaceAll(' ', '-');
    final count = counts[slug] ?? 0;
    anchors.add(count == 0 ? slug : '$slug-$count');
    counts[slug] = count + 1;
  }
  return anchors;
}
