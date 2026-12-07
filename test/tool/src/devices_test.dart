import 'package:flutter_test/flutter_test.dart';

import '../../../tool/src/devices.dart';

String _product(String table) => '# Product\n\n## Devices\n\n$table\n## Next\n';

const _header = '| Device | Orientations |\n|---|---|\n';

void main() {
  group('readDevices', () {
    test('reads each device with its orientations in table order', () {
      final result = readDevices(
        _product(
          '$_header| phone | portrait, landscape |\n| tablet | landscape |\n',
        ),
      );

      expect(result.errors, isEmpty);
      expect(result.devices, {
        'phone': ['portrait', 'landscape'],
        'tablet': ['landscape'],
      });
      expect(result.devices.keys, ['phone', 'tablet']);
    });

    test('stops at the next heading', () {
      final result = readDevices(
        '${_product('$_header| phone | portrait |\n')}| tablet | portrait |\n',
      );

      expect(result.errors, isEmpty);
      expect(result.devices.keys, ['phone']);
    });

    test('reports a missing section and a second one', () {
      expect(
        readDevices('# Product\n').errors.single.message,
        contains('found 0'),
      );
      expect(
        readDevices('${_product('$_header| phone | portrait |\n')}## Devices\n')
            .errors
            .single,
        (line: 10, message: 'needs one "## Devices" section, found 2'),
      );
    });

    test('reports a section without a device row', () {
      expect(
        readDevices(_product(_header)).errors.single.message,
        'the section has no table row with a device',
      );
    });

    test('reports a wrong header', () {
      expect(
        readDevices(
          _product(
            '| Class | Orientations |\n|---|---|\n| phone | portrait |\n',
          ),
        ).errors.single,
        (line: 5, message: 'the table header is | Device | Orientations |'),
      );
    });

    test('reports an unknown device, a repeated one and the wrong order', () {
      final result = readDevices(
        _product(
          '$_header| watch | portrait |\n| tablet | portrait |\n'
          '| phone | portrait |\n| tablet | portrait |\n',
        ),
      );

      expect([for (final error in result.errors) error.line], [7, 9, 10]);
      expect(result.errors.first.message, contains('unknown device "watch"'));
      expect(result.devices.keys, ['tablet']);
    });

    test('reports unknown, repeated, unordered and missing orientations', () {
      final result = readDevices(
        _product(
          '$_header| phone | landscape, portrait |\n'
          '| tablet | portrait, portrait |\n',
        ),
      );
      expect([for (final error in result.errors) error.line], [7, 8]);

      expect(
        readDevices(_product('$_header| phone | upright |\n')).errors,
        hasLength(1),
      );
      expect(
        readDevices(_product('$_header| phone |  |\n')).errors,
        hasLength(1),
      );
    });

    test('reports a row without two cells', () {
      expect(
        readDevices(_product('$_header| phone |\n')).errors.single.message,
        'a row has two cells',
      );
    });
  });
}
