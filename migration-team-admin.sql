-- 旧版数据库升级：创建独立管理员团队、邀请员工入队，并修复 RLS 的递归策略。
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
create or replace function public.current_team_id() returns uuid language sql stable security definer set search_path=public as $$select team_id from public.profiles where id=auth.uid()$$;
revoke all on function public.current_team_id() from public; grant execute on function public.current_team_id() to authenticated;
drop policy if exists "team profiles visible" on public.profiles;
drop policy if exists "admins manage team roles" on public.profiles;
drop policy if exists "team members read events" on public.events;
drop policy if exists "team member creates own events" on public.events;
drop policy if exists "admin or owner updates events" on public.events;
drop policy if exists "admin or owner deletes events" on public.events;
drop policy if exists "admins read invitations" on public.invitations;
drop policy if exists "authenticated reads own team" on public.teams;
create policy "team profiles visible" on public.profiles for select to authenticated using(team_id=public.current_team_id());
create policy "admins manage team roles" on public.profiles for update to authenticated using(public.is_admin() and team_id=public.current_team_id()) with check(team_id=public.current_team_id());
create policy "team members read events" on public.events for select to authenticated using(team_id=public.current_team_id());
create policy "team member creates own events" on public.events for insert to authenticated with check(team_id=public.current_team_id() and owner_id=auth.uid());
create policy "admin or owner updates events" on public.events for update to authenticated using(team_id=public.current_team_id() and (public.is_admin() or owner_id=auth.uid())) with check(team_id=public.current_team_id() and (public.is_admin() or owner_id=auth.uid()));
create policy "admin or owner deletes events" on public.events for delete to authenticated using(team_id=public.current_team_id() and (public.is_admin() or owner_id=auth.uid()));
create policy "admins read invitations" on public.invitations for select to authenticated using(public.is_admin() and team_id=public.current_team_id());
create policy "authenticated reads own team" on public.teams for select to authenticated using(id=public.current_team_id());
grant select,update on public.profiles to authenticated;
grant select,insert,update,delete on public.events to authenticated;
grant select on public.invitations,public.teams to authenticated;
