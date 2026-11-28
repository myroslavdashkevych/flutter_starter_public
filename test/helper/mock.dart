import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_starter/domain/entity/settings.dart';
import 'package:flutter_starter/domain/repository/auth_repository.dart';
import 'package:flutter_starter/domain/repository/character_repository.dart';
import 'package:flutter_starter/domain/repository/favorite_repository.dart';
import 'package:flutter_starter/domain/repository/settings_repository.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mocktail/mocktail.dart';

class MockSettingsRepository extends Mock implements SettingsRepository {}

class MockCharacterRepository extends Mock implements CharacterRepository {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockFavoriteRepository extends Mock implements FavoriteRepository {}

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockFirebaseUser extends Mock implements User {}

class MockUserCredential extends Mock implements UserCredential {}

class MockUserInfo extends Mock implements UserInfo {}

class MockAdditionalUserInfo extends Mock implements AdditionalUserInfo {}

class MockIdTokenResult extends Mock implements IdTokenResult {}

class MockGoogleSignIn extends Mock implements GoogleSignIn {}

class MockGoogleSignInAccount extends Mock implements GoogleSignInAccount {}

class MockFirebaseAppCheck extends Mock implements FirebaseAppCheck {}

void registerFallbackValues() {
  registerFallbackValue(const Settings());
  registerFallbackValue(
    EmailAuthProvider.credential(email: 'fallback@example.com', password: 'x'),
  );
  registerFallbackValue(AppleAuthProvider());
  registerFallbackValue(const AndroidDebugProvider());
  registerFallbackValue(const AppleDebugProvider());
}
