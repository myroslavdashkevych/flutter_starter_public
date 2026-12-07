// The Devices table of doc/spec/product.md, which tool/check_spec.dart
// matches against the platform settings and tool/check_design.dart against
// the mockups. Add new helpers here with a unit test.

const productPath = 'doc/spec/product.md';

/// The device classes a project may declare, in the order of the table, of
/// the design folders and of a `Design:` line.
const deviceClasses = ['phone', 'tablet'];

/// The orientations a device may declare, in the order of a table row.
const deviceOrientations = ['portrait', 'landscape'];

const _heading = '## Devices';

final _row = RegExp(r'^\|(.*)\|\s*$');
final _newline = RegExp(r'\r?\n');

/// The Devices table of [productMd] (the content of doc/spec/product.md):
/// each declared device with its orientations, in table order, and the
/// format errors with their lines. The section is the one `## Devices`
/// heading; its table has the header `| Device | Orientations |` and one row
/// per device class of [deviceClasses], in that order, with orientations of
/// [deviceOrientations], in that order, separated by `, `.
({Map<String, List<String>> devices, List<({int line, String message})> errors})
readDevices(String productMd) {
  final lines = productMd.split(_newline);
  final errors = <({int line, String message})>[];
  final starts = [
    for (var i = 0; i < lines.length; i++)
      if (lines[i].trimRight() == _heading) i,
  ];
  if (starts.length != 1) {
    return (
      devices: const {},
      errors: [
        (
          line: starts.length > 1 ? starts[1] + 1 : 1,
          message: 'needs one "$_heading" section, found ${starts.length}',
        ),
      ],
    );
  }
  final devices = <String, List<String>>{};
  var rows = 0;
  for (var i = starts.single + 1; i < lines.length; i++) {
    if (lines[i].startsWith('#')) break;
    final row = _row.firstMatch(lines[i]);
    if (row == null) continue;
    final cells = [for (final cell in row[1]!.split('|')) cell.trim()];
    rows++;
    if (rows == 1) {
      if (cells.join('|') != 'Device|Orientations') {
        errors.add((
          line: i + 1,
          message: 'the table header is | Device | Orientations |',
        ));
      }
      continue;
    }
    // The second row separates the header from the data.
    if (rows == 2) continue;
    if (cells.length != 2) {
      errors.add((line: i + 1, message: 'a row has two cells'));
      continue;
    }
    final [device, orientations] = cells;
    final known = deviceClasses.indexOf(device);
    if (known < 0) {
      errors.add((
        line: i + 1,
        message:
            'unknown device "$device"; a device is one of '
            '${deviceClasses.join(', ')}',
      ));
      continue;
    }
    if (devices.containsKey(device) ||
        devices.keys.any((other) => deviceClasses.indexOf(other) > known)) {
      errors.add((
        line: i + 1,
        message:
            'the devices are listed once each, in the order '
            '${deviceClasses.join(', ')}',
      ));
      continue;
    }
    final listed = orientations.split(', ');
    final expected = [
      for (final orientation in deviceOrientations)
        if (listed.contains(orientation)) orientation,
    ];
    if (orientations.isEmpty || listed.join(',') != expected.join(',')) {
      errors.add((
        line: i + 1,
        message:
            'the orientations of $device are one or more of '
            '${deviceOrientations.join(', ')}, once each, in that order',
      ));
      continue;
    }
    devices[device] = expected;
  }
  if (rows < 3 && errors.isEmpty) {
    errors.add((
      line: starts.single + 1,
      message: 'the section has no table row with a device',
    ));
  }
  return (devices: devices, errors: errors);
}
