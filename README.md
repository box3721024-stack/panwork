# P&P+WORK 动态团队日程

前端发布在 Vercel，账号和共享数据由 Supabase Auth/Postgres 提供。每个管理员账号对应一个独立公司团队，每个团队最多 20 人。管理员直接注册创建团队，员工必须使用管理员生成的一次性邀请链接加入该团队。

## 权限规则
- 管理员可查看并编辑团队所有成员创建的日程，并管理员工账号角色、发出邀请。
- 员工可查看团队全部日程；只能创建和编辑/删除自己创建的日程，其他成员的日程只读。
- 所有权限由数据库 Row Level Security (RLS) 强制执行。
- 每个邀请链接使用一次即失效；受邀注册账号默认是员工；管理员直接注册会建立独立团队。

## 1. 配置 Supabase
1. 创建 Supabase 项目，在 SQL Editor 执行最新的 `schema.sql`。
2. Authentication 中启用 Email 登录。正式使用建议保持邮箱验证。
3. 管理员打开网站根网址，选择“注册管理员/创建团队”，输入邮箱、密码、姓名和公司/团队名称。注册后会创建独立团队并成为该团队管理员。
4. 编辑 `config.js`，填入 Supabase Project URL 和 anon/public key。不要填 service_role key。
5. 管理员登录网站后，在“账号与邀请管理”中生成一次性员工邀请链接并私下发送。员工通过链接注册后加入邀请人所在团队。

每个团队最多 20 个账号；管理员直接创建团队，员工必须使用管理员邀请链接。

## 2. 发布到 Vercel
导入 GitHub 仓库 `box3721024-stack/panwork`。Framework Preset 选 Other，Build Command 留空，Output Directory 留空或 `.`，然后 Deploy。入口文件为根目录 `index.html`。

`config.js` 仅存放可公开的 Supabase URL 和 anon key。不要提交数据库密码或 service_role 密钥。

已有项目请在 Supabase SQL Editor 执行 `migration-team-admin.sql`，修复管理员团队注册逻辑及 RLS 策略；新项目执行 `schema.sql`。
