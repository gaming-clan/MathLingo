import 'package:flutter_test/flutter_test.dart';
import 'package:math_lingo/features/auth/services/auth_service.dart';

void main() {
  group('AuthService.mapAuthErrorCode (Supabase → ARB)', () {
    const cases = {
      'user_already_exists': 'authErrorEmailInUse',
      'email_exists': 'authErrorEmailInUse',
      'email_address_invalid': 'authErrorInvalidEmail',
      'weak_password': 'authErrorWeakPassword',
      'user_not_found': 'authErrorUserNotFound',
      'invalid_credentials': 'authErrorWrongPassword',
      'over_request_rate_limit': 'authErrorTooManyRequests',
      'over_email_send_rate_limit': 'authErrorTooManyRequests',
      'user_banned': 'authErrorUserDisabled',
    };

    cases.forEach((code, key) {
      test('$code → $key', () {
        expect(AuthService.mapAuthErrorCode(code), key);
      });
    });

    test('kod i panjohur ose null → authErrorUnknown', () {
      expect(AuthService.mapAuthErrorCode('something_new'), 'authErrorUnknown');
      expect(AuthService.mapAuthErrorCode(null), 'authErrorUnknown');
    });
  });
}
