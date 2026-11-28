import 'package:flutter/services.dart';
import 'package:flutter_starter/data/auth/data_source/auth_apple_data_source.dart';
import 'package:flutter_starter/data/auth/data_source/auth_apple_exception.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const methods = MethodChannel('flutter_starter/apple_credential');
  const revocations = EventChannel('flutter_starter/apple_credential_revoked');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final dataSource = AuthAppleDataSource();

  tearDown(() {
    messenger.setMockMethodCallHandler(methods, null);
    messenger.setMockStreamHandler(revocations, null);
  });

  test('AUTH-21.1: asks for the state of the given user', () async {
    MethodCall? asked;
    messenger.setMockMethodCallHandler(methods, (call) async {
      asked = call;
      return 'authorized';
    });

    final state = await dataSource.credentialState('apple-1');

    expect(state, 'authorized');
    expect(asked?.method, 'getCredentialState');
    expect(asked?.arguments, {'userId': 'apple-1'});
  });

  test('AUTH-23.3: a channel error becomes an exception', () async {
    messenger.setMockMethodCallHandler(
      methods,
      (_) async => throw PlatformException(code: 'AKAuthenticationError -7003'),
    );

    await expectLater(
      dataSource.credentialState('apple-1'),
      throwsA(
        isA<AuthAppleException>()
            .having(
              (e) => e.failure,
              'failure',
              const Failure.auth(AuthFailureReason.unknown),
            )
            .having((e) => e.code, 'code', 'AKAuthenticationError -7003'),
      ),
    );
  });

  test('AUTH-21.3: emits each revocation that iOS reports', () async {
    messenger.setMockStreamHandler(
      revocations,
      MockStreamHandler.inline(
        onListen: (_, events) {
          events
            ..success(true)
            ..success(true)
            ..endOfStream();
        },
      ),
    );

    expect(await dataSource.revocations().length, 2);
  });
}
