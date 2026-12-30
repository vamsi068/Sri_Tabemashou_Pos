/// Shared Supabase backend configuration for Sri Tabemashou POS.
/// Points to the exact same Supabase Data API and API key as your Web Storefront.
abstract final class PosSupabaseConfig {
  static const String projectUrl = 'https://zevojyhbujsyieftyamz.supabase.co';
  static const String restBaseUrl = '$projectUrl/rest/v1';
  static const String authBaseUrl = '$projectUrl/auth/v1';
  static const String storageBaseUrl = '$projectUrl/storage/v1';
  static const String menuImagesBucket = 'menu-images';
  static const String defaultAdminEmail = 'sritabemashou@gmail.com';
  static const String publishableKey =
      'sb_publishable_Bd47fXo0VbPcf-XthjB8YA_QCUC892Y';

  static Uri tableUri(String table, [Map<String, String>? query]) {
    final uri = Uri.parse('$restBaseUrl/$table');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  static Uri rpcUri(String functionName) =>
      Uri.parse('$restBaseUrl/rpc/$functionName');

  static Uri authUri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$authBaseUrl/$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  static Uri storageUploadUri(String objectPath) =>
      Uri.parse('$storageBaseUrl/object/$menuImagesBucket/$objectPath');

  static String storagePublicUrl(String objectPath) =>
      '$storageBaseUrl/object/public/$menuImagesBucket/$objectPath';
}
