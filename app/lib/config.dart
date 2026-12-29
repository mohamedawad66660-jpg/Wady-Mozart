/// تُمرَّر القيم وقت التشغيل عبر --dart-define (انظر README)
class Config {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const backendUrl = String.fromEnvironment('BACKEND_URL');
}
