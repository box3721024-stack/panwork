// 填入 Supabase 项目 Settings -> API 中的 Project URL 和 anon/public key。
// 此 anon key 可公开，数据库安全由 schema.sql 中的 RLS 策略控制；绝不要填 service_role key。
window.APP_CONFIG = {
  SUPABASE_URL: 'https://YOUR_PROJECT.supabase.co',
  SUPABASE_ANON_KEY: 'YOUR_SUPABASE_ANON_PUBLIC_KEY'
};
