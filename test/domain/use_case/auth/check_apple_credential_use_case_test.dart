import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/apple_credential_state.dart';
import 'package:flutter_starter/domain/use_case/auth/check_apple_credential_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/mock.dart';

void main() {
  late MockAuthRepository repository;

  setUp(() {
    repository = MockAuthRepository();
    when(repository.signOut).thenAnswer((_) async => const Ok(null));
  });

  Future<Result<bool>> check(Result<AppleCredentialState?> state) {
    when(repository.appleCredentialState).thenAnswer((_) async => state);
    return CheckAppleCredentialUseCase(repository)(());
  }

  test('AUTH-21.4: a guest or a non-Apple session is not checked', () async {
    final result = await check(const Ok(null));

    expect(result, isA<Ok<bool>>().having((r) => r.value, 'value', false));
    verifyNever(repository.signOut);
  });

  for (final state in [
    AppleCredentialState.revoked,
    AppleCredentialState.notFound,
  ]) {
    test('AUTH-22.1, AUTH-22.2: ${state.name} signs out', () async {
      final result = await check(Ok(state));

      expect(result, isA<Ok<bool>>().having((r) => r.value, 'value', true));
      verify(repository.signOut).called(1);
    });
  }

  test('a failed sign-out is passed through', () async {
    when(repository.signOut)
        .thenAnswer((_) async => const Err(Failure.network()));

    final result = await check(const Ok(AppleCredentialState.revoked));

    expect(result, isA<Err<bool>>());
  });

  for (final state in [
    AppleCredentialState.authorized,
    AppleCredentialState.transferred,
  ]) {
    test('AUTH-23.1, AUTH-23.2: ${state.name} keeps the session', () async {
      final result = await check(Ok(state));

      expect(result, isA<Ok<bool>>().having((r) => r.value, 'value', false));
      verifyNever(repository.signOut);
    });
  }

  test('AUTH-23.3: a failed check keeps the session', () async {
    final result = await check(
      const Err(Failure.auth(AuthFailureReason.unknown)),
    );

    expect(result, isA<Err<bool>>());
    verifyNever(repository.signOut);
  });
}
