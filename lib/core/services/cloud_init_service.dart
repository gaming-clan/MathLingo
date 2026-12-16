import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Menaxhon inicializimin e Supabase pas consent-it prindëror.
///
/// Supabase **nuk inicializohet automatikisht** në `main()`.
/// Thirret VETËM kur prindi nis rrjedhën e regjistrimit/hyrjes nga SettingsScreen.
///
/// URL-ja dhe çelësi publik (publishable) jepen në kohë build-i dhe nuk
/// ruhen në repo:
///
/// ```
/// flutter run --dart-define-from-file=supabase.env.json
/// ```
///
/// Çelësi publik është i sigurt në klient — siguria zbatohet nga RLS.
/// KURRË mos vendos këtu fjalëkalimin e databazës apo çelësin `service_role`.
abstract final class CloudInitService {
  static const String _url = String.fromEnvironment('SUPABASE_URL');
  static const String _publishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  /// A janë dhënë URL-ja dhe çelësi në build?
  static bool get isConfigured => _url.isNotEmpty && _publishableKey.isNotEmpty;

  static SupabaseClient get client => Supabase.instance.client;

  /// Inicializon Supabase. I sigurt për thirrje të shumëfishta.
  static Future<bool> initialize() async {
    if (_initialized) return true;
    if (!isConfigured) {
      debugPrint('[Cloud] SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY mungojnë.');
      return false;
    }

    try {
      await Supabase.initialize(
        url: _url,
        publishableKey: _publishableKey,
        // Lidhjet e rivendosjes trajtohen nga PasswordRecoveryLinkHandler,
        // i cili inicializon Supabase vetë kur aplikacioni hapet nga lidhja.
        authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
      );
      _initialized = true;
      debugPrint('[Cloud] Supabase u inicializua pas consent-it.');
      return true;
    } catch (e) {
      debugPrint('[Cloud] Gabim inicializimi: $e');
      return false;
    }
  }

  /// Rinicio gjendjen (për fshirje llogarie ose logout).
  static void reset() {
    _initialized = false;
  }
}
