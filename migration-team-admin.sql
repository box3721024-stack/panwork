-- 已执行过旧版 schema.sql 的项目请执行此迁移：管理员注册创建独立团队，员工邀请加入对应团队，每队20人。
create or replace function public.create_profile_for_signup() returns trigger language plpgsql security definer set search_path=public as $$
declare inv public.invitations%rowtype; n integer; token text; tid uuid; team_label text; display_label text;
begin
 perform pg_advisory_xact_lock(782114);
 display_label:=coalesce(nullif(new.raw_user_meta_data->>'display_name',''),split_part(new.email,'@',1));
 token:=new.raw_user_meta_data->>'invite_token';
 if token is null or length(token)<20 then
   team_label:=coalesce(nullif(new.raw_user_meta_data->>'team_name',''),display_label||'团队');
   insert into public.teams(name) values(team_label||' · '||left(new.id::text,6)) returning id into tid;
   insert into public.profiles(id,email,display_name,role,team_id) values(new.id,new.email,display_label,'admin',tid);
   return new;
 end if;
 select * into inv from public.invitations where token_hash=encode(digest(token,'sha256'),'hex') and used_at is null for update;
 if not found then raise exception '邀请码无效或已使用'; end if;
 select count(*) into n from public.profiles where team_id=inv.team_id;
 if n>=20 then raise exception '该团队账号已达到20人上限'; end if;
 insert into public.profiles(id,email,display_name,role,team_id) values(new.id,new.email,display_label,'employee',inv.team_id);
 update public.invitations set used_at=now() where id=inv.id;
 return new;
end $$;
