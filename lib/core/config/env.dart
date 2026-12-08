/// إعدادات الاتصال بـ Supabase.
/// المفتاح من نوع publishable وهو آمن للتطبيق، ويعتمد الأمان على سياسات RLS.
/// لا يُوضع أبداً مفتاح service_role هنا.
class Env {
  Env._();

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://kypscsachergiuocuffm.supabase.co',
  );

  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_1PnyQ3d8PN48xpOw84tagg_c7MHtR1U',
  );

  /// رابط العودة بعد التحقق من البريد أو تسجيل الدخول عبر مزود خارجي.
  static const authRedirect = 'com.madrasati.app://login-callback/';
}
