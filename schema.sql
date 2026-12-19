-- 在空的 Supabase 项目 SQL Editor 执行。单一默认团队，账号总数上限 20。
create extension if not exists pgcrypto;
create table if not exists public.teams(id uuid primary key default gen_random_uuid(),name text not null unique);
insert into public.teams(name) values('默认团队') on conflict(name) do nothing;
create table if not exists public.invitations(
  id uuid primary key default gen_random_uuid(), token_hash text not null unique,
  team_id uuid not null references public.teams(id), invited_by uuid references auth.users(id),
  used_at timestamptz, created_at timestamptz not null default now()
);
create table if not exists public.profiles(
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null, display_name text not null,
  role text not null default 'employee' check(role in ('admin','employee')),
  team_id uuid not null references public.teams(id), created_at timestamptz not null default now()
);
create table if not exists public.events(
  id uuid primary key default gen_random_uuid(), title text not null,
  starts_at timestamptz not null, ends_at timestamptz not null,
  status text not null default 'progress' check(status in ('progress','done')),
  priority text not null default 'normal' check(priority in ('normal','high','low')),
  location text not null default '', notes text not null default '',
  owner_id uuid not null references public.profiles(id), team_id uuid not null references public.teams(id),
  created_at timestamptz not null default now(), constraint event_time_order check(ends_at>=starts_at)
);
alter table public.profiles enable row level security; alter table public.events enable row level security; alter table public.invitations enable row level security; alter table public.teams enable row level security;
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path=public as $$select exists(select 1 from public.profiles where id=auth.uid() and role='admin')$$;
revoke all on function public.is_admin() from public; grant execute on function public.is_admin() to authenticated;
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
drop trigger if exists on_auth_user_created_profile on auth.users;
create trigger on_auth_user_created_profile after insert on auth.users for each row execute function public.create_profile_for_signup();
create or replace function public.issue_invitation(p_token text) returns void language plpgsql security definer set search_path=public as $$
declare tid uuid; begin
 if not public.is_admin() then raise exception '仅管理员可邀请成员'; end if;
 select team_id into tid from public.profiles where id=auth.uid();
 insert into public.invitations(token_hash,team_id,invited_by) values(encode(digest(p_token,'sha256'),'hex'),tid,auth.uid());
end $$;
revoke all on function public.issue_invitation(text) from public; grant execute on function public.issue_invitation(text) to authenticated;
create policy "team profiles visible" on public.profiles for select to authenticated using(team_id=(select team_id from public.profiles where id=auth.uid()));
create policy "admins manage team roles" on public.profiles for update to authenticated using(public.is_admin() and team_id=(select team_id from public.profiles where id=auth.uid())) with check(team_id=(select team_id from public.profiles where id=auth.uid()));
create policy "team members read events" on public.events for select to authenticated using(team_id=(select team_id from public.profiles where id=auth.uid()));
create policy "team member creates own events" on public.events for insert to authenticated with check(team_id=(select team_id from public.profiles where id=auth.uid()) and owner_id=auth.uid());
create policy "admin or owner updates events" on public.events for update to authenticated using(team_id=(select team_id from public.profiles where id=auth.uid()) and (public.is_admin() or owner_id=auth.uid())) with check(team_id=(select team_id from public.profiles where id=auth.uid()) and (public.is_admin() or owner_id=auth.uid()));
create policy "admin or owner deletes events" on public.events for delete to authenticated using(team_id=(select team_id from public.profiles where id=auth.uid()) and (public.is_admin() or owner_id=auth.uid()));
create policy "admins read invitations" on public.invitations for select to authenticated using(public.is_admin() and team_id=(select team_id from public.profiles where id=auth.uid()));
create policy "authenticated reads own team" on public.teams for select to authenticated using(id=(select team_id from public.profiles where id=auth.uid()));
grant select,update on public.profiles to authenticated; grant select,insert,update,delete on public.events to authenticated; grant select on public.invitations,public.teams to authenticated;
-- 管理员直接注册会创建独立团队；受邀注册的员工加入邀请人团队。每个团队最多20人。
