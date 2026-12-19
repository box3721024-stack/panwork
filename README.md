# P&P+WORK 动态团队日程

前端发布在 Vercel，账号和共享数据由 Supabase Auth/Postgres 提供。团队采用一个默认团队，最多 20 个账号。员工不能自行开放注册，必须使用管理员生成的一次性邀请链接。

## 权限规则
- 管理员可查看并编辑团队所有成员创建的日程，并管理员工账号角色、发出邀请。
- 员工可查看团队全部日程；只能创建和编辑/删除自己创建的日程，其他成员的日程只读。
- 所有权限由数据库 Row Level Security (RLS) 强制执行。
- 每个邀请链接使用一次即失效；注册账号默认是员工。

## 1. 配置 Supabase
1. 创建 Supabase 项目，在 SQL Editor 执行 `schema.sql`。
2. Authentication 中启用 Email 登录。正式使用建议保持邮箱验证。
3. 按 `schema.sql` 末尾步骤创建一次性首位管理员邀请，打开邀请注册链接注册管理员账号。
4. 在 Table Editor 的 `profiles` 表将首个管理员的 `role` 改为 `admin`。
5. 编辑 `config.js`，填入 Supabase Project URL 和 anon/public key。不要填 service_role key。
6. 管理员登录网站后，在“账号与邀请管理”中生成员工邀请链接并私下发送。员工打开链接设置姓名、邮箱和密码，注册后加入默认团队。

## 2. 发布到 Vercel
导入 GitHub 仓库 `box3721024-stack/panwork`。Framework Preset 选 Other，Build Command 留空，Output Directory 留空或 `.`，然后 Deploy。入口文件为根目录 `index.html`。

`config.js` 仅存放可公开的 Supabase URL 和 anon key。不要提交数据库密码或 service_role 密钥。
