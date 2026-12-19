-- Learnook DEV sample data. Run on the dev project only (learnook dev), never on production.
-- Safe to run again: everything uses fixed ids; running it again repairs sample text and skips everything else.
-- Sample parents sign in with no password and are marked as sample accounts (email ends in @sample.learnook.test).
-- At the end, every real account is connected to a few sample parents, gets past chats with them, and
-- real accounts already connected to each other get a past chat too.
begin;

-- 0. The Gather update (migration 20261219000005), included so this file works on its own.
-- Gather details the app shows without reading other parents' profiles.
alter table public.events
  add column if not exists host_name text not null default '' check (char_length(host_name) <= 80),
  add column if not exists host_role text not null default 'Parent host' check (char_length(host_role) <= 40),
  -- One of the app's built-in cover pictures; uploaded photos come later (Storage).
  add column if not exists cover_name text;

alter table public.event_questions
  add column if not exists asker_name text not null default '' check (char_length(asker_name) <= 80);

-- How many places are booked on each event, without showing who booked (bookings stay private).
create or replace function public.event_booking_counts(ids uuid[])
returns table (event_id uuid, places bigint)
language sql stable security definer set search_path = public as $$
  select b.event_id, sum(b.places)::bigint from public.event_bookings b
  where b.event_id = any(ids) group by b.event_id
$$;
revoke all on function public.event_booking_counts(uuid[]) from public, anon;
grant execute on function public.event_booking_counts(uuid[]) to authenticated;


-- 1. Sample accounts (the sign-up trigger makes each one's profile)
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', 'authenticated', 'authenticated', 'sara.patel@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '68c5f3e7-b379-5775-9ecb-18a813561771', 'authenticated', 'authenticated', 'daniel@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'authenticated', 'authenticated', 'preeti@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '6480f61c-d210-5f48-96f4-607ff0a81795', 'authenticated', 'authenticated', 'sneha@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', 'authenticated', 'authenticated', 'meera.iyer@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '4729c7fa-35ff-5641-8360-4e07a47d17fc', 'authenticated', 'authenticated', 'rahul.menon@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', 'authenticated', 'authenticated', 'divya.raman@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '02d3faa9-a9a8-5df2-ba4b-b853ebf492f3', 'authenticated', 'authenticated', 'karthik.subramanian@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '8a232bc0-4432-5b24-89d8-4f4efc4bee98', 'authenticated', 'authenticated', 'nisha.verma@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '408967ee-4d7f-5ffc-9e6d-f0423c582ae0', 'authenticated', 'authenticated', 'farah.khan@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '6575cc14-4f05-5648-be31-26529bbf08d3', 'authenticated', 'authenticated', 'priya.nair@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '16a60d62-4ca4-5b6a-b3fe-e918f198ef78', 'authenticated', 'authenticated', 'amit.deshmukh@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'e1d1a811-f99f-52e0-aaa7-5eae3d60b109', 'authenticated', 'authenticated', 'pooja.kulkarni@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '68c74ac3-7b64-5939-821f-3ca1d1b679d6', 'authenticated', 'authenticated', 'maria.d.souza@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '39ce2038-957d-55e9-8f51-fb4e19a8a00a', 'authenticated', 'authenticated', 'rohan.naik@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'aac52d44-46c6-5483-8a5f-ac77a5a83a97', 'authenticated', 'authenticated', 'anita.fernandes@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '8bffa290-7c09-5202-9d8d-35cb3e65b2f3', 'authenticated', 'authenticated', 'suresh.gowda@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '1d7792c4-c69b-516f-94d3-a1d9770fb28d', 'authenticated', 'authenticated', 'lakshmi.rao@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '952a2cd5-d18c-5c43-bb6b-20d29626f0f1', 'authenticated', 'authenticated', 'neha.sharma@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '915ef936-ffed-5750-8f8e-ea9b39990702', 'authenticated', 'authenticated', 'vikram.singh@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '318eb2bf-f3d8-5a27-beca-574a7c9efa5d', 'authenticated', 'authenticated', 'aditi.joshi@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'fe4090ce-1738-552e-b8b5-220dc6460846', 'authenticated', 'authenticated', 'srinivas.reddy@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'b1c59747-9057-5a25-947e-2d8755eccabf', 'authenticated', 'authenticated', 'emma.clarke@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '524b1322-726d-56ae-91c9-37810d4aeb2c', 'authenticated', 'authenticated', 'wei.tan@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '81635a97-4c8e-5ce6-8c2c-790059a77342', 'authenticated', 'authenticated', 'sunita.chauhan@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'cf243320-8a1f-5f03-9dff-5ee02c878ace', 'authenticated', 'authenticated', 'curious.minds.club@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'f020009d-adde-58d8-a9bd-2260cbe12748', 'authenticated', 'authenticated', 'makers.circle@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '3f116a67-1935-535a-806d-ec1bfad3e14b', 'authenticated', 'authenticated', 'green.trails.club@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '5a22376b-4be5-59fc-8e87-bc4a7d9b2382', 'authenticated', 'authenticated', 'code.kids.chennai@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'fa729e5c-985e-53e0-8374-96665f3a71ab', 'authenticated', 'authenticated', 'priya.raman@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'f2c3759d-03f8-5712-8365-453c854586db', 'authenticated', 'authenticated', 'beat.street.studio@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '0f168bcc-6ee6-5436-84c6-bb641e934cb3', 'authenticated', 'authenticated', 'rohan.mehta@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '4eb6d140-dfd3-5238-abe5-11d2a055fd64', 'authenticated', 'authenticated', 'learn.together.online@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '0fd75f89-4563-5b9f-9157-f4e7dc4219dc', 'authenticated', 'authenticated', 'smash.academy@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'f9516e30-fee3-5f81-b2e3-80d349e8b2e9', 'authenticated', 'authenticated', 'anita.varghese@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token,
  email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '7b16e01b-b275-54b2-bbde-98fe0864ee9c', 'authenticated', 'authenticated', 'asha.patel@sample.learnook.test', '', now(),
  '{"provider":"email","providers":["email"],"sample":true}', '{}', now() - interval '60 days', now(), '', '', '', '')
on conflict (id) do nothing;

-- 2. Profiles and children
update public.profiles set display_name = 'Sara Patel', bio = 'We love following Arya’s big space questions and turning everyday things into creative play. We’d love to meet other curious families.', interests = array['Space','Reading','Art','Nature']::text[], looking_for = array['Learning groups','Weekend outings']::text[], place = 'Potheri', city = 'Chennai', country = 'India' where id = '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('46194e97-4c17-5053-a56e-be461b93f1c4', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', 'Arya', 13, 'Level A', array['Space','Reading','Art','Nature']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Daniel', bio = 'Weekend tinkerers and trail walkers. Leo builds something new every week and we like sharing what works.', interests = array['Coding','Nature','Sports']::text[], looking_for = array['Swapping ideas','Weekend outings']::text[], place = 'Guduvanchery', city = 'Chennai', country = 'India' where id = '68c5f3e7-b379-5775-9ecb-18a813561771';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('ec752df5-f459-57a7-a691-b80cf3fe0db8', '68c5f3e7-b379-5775-9ecb-18a813561771', 'Leo', 11, 'Level A', array['Coding','Nature','Sports']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Preeti', bio = 'Story-time lovers. We spend a lot of time in the park and would like regular meet-ups for the kids.', interests = array['Reading','Animals']::text[], looking_for = array['Playdates','Learning groups']::text[], place = 'Urapakkam', city = 'Chennai', country = 'India' where id = '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('a01c97fe-74fe-5ef9-a07e-fec4328932aa', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'Ananya', 8, 'Level A', array['Reading','Animals']::text[]) on conflict (id) do nothing;
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('4a63a1d4-5d63-5d0d-8695-8ac8160d3f68', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'Ankit', 5, 'Foundation', array['Music','Animals']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Sneha', bio = 'Arts, crafts and stargazing. Noah asks a new question about the sky every evening.', interests = array['Space','Art']::text[], looking_for = array['Playdates','Weekend outings']::text[], place = 'Kattankulathur', city = 'Chennai', country = 'India' where id = '6480f61c-d210-5f48-96f4-607ff0a81795';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('2ad872cc-dcfd-5845-82c2-8a55a8f7969b', '6480f61c-d210-5f48-96f4-607ff0a81795', 'Noah', 7, 'Foundation', array['Space','Art']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Meera Iyer', bio = 'Kabir builds little robots from scrap and plays chess every evening. We’d love to find a small group to learn with.', interests = array['Coding','Music']::text[], looking_for = array['Learning groups','Swapping ideas']::text[], place = 'Potheri', city = 'Chennai', country = 'India' where id = 'd8b60ff1-4d91-573d-849f-fbae159d6ff8';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('4ed51ad1-fef7-56b8-8f90-cd87ae845a68', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', 'Kabir', 10, 'Level A', array['Coding','Music']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Rahul Menon', bio = 'We volunteer at an animal shelter on weekends and keep a nature journal. Always up for a trail walk.', interests = array['Animals','Nature','Art']::text[], looking_for = array['Weekend outings','Playdates']::text[], place = 'Maraimalai Nagar', city = 'Chennai', country = 'India' where id = '4729c7fa-35ff-5641-8360-4e07a47d17fc';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('85f7f349-39ae-5aba-b2b3-4c92552c45ee', '4729c7fa-35ff-5641-8360-4e07a47d17fc', 'Diya', 9, 'Level A', array['Animals','Nature','Art']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Divya Raman', bio = 'Aarav plays cricket every morning and reads everything he can find. We want a regular meet-up group.', interests = array['Sports','Reading']::text[], looking_for = array['Learning groups','Playdates']::text[], place = 'Tambaram', city = 'Chennai', country = 'India' where id = 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('40942527-3004-5ea8-a59a-1f0949bb7b66', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', 'Aarav', 12, 'Level B', array['Sports','Reading']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Karthik Subramanian', bio = 'Isha is learning the keyboard and loves story circles. We’re new to homeschooling and keen to meet families.', interests = array['Music','Reading']::text[], looking_for = array['Playdates','Swapping ideas']::text[], place = 'Chengalpattu', city = 'Chennai', country = 'India' where id = '02d3faa9-a9a8-5df2-ba4b-b853ebf492f3';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('8907e585-94e5-5b58-b617-1f1a2c21cdfd', '02d3faa9-a9a8-5df2-ba4b-b853ebf492f3', 'Isha', 6, 'Foundation', array['Music','Reading']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Nisha Verma', bio = 'Rohan built his own telescope mount and is learning Python. We’d love to connect with older kids who enjoy science.', interests = array['Space','Coding']::text[], looking_for = array['Learning groups','Weekend outings']::text[], place = 'Urapakkam', city = 'Chennai', country = 'India' where id = '8a232bc0-4432-5b24-89d8-4f4efc4bee98';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('35ac7c87-da4f-5eaf-b1ef-ef7feba2f05b', '8a232bc0-4432-5b24-89d8-4f4efc4bee98', 'Rohan', 14, 'Level B', array['Space','Coding']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Farah Khan', bio = 'We garden together and paint almost every day. Looking for relaxed, creative get-togethers.', interests = array['Art','Nature']::text[], looking_for = array['Playdates','Weekend outings']::text[], place = 'Guduvanchery', city = 'Chennai', country = 'India' where id = '408967ee-4d7f-5ffc-9e6d-f0423c582ae0';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('86dfc47a-11f9-5183-8e6f-3420159816ab', '408967ee-4d7f-5ffc-9e6d-f0423c582ae0', 'Zaid', 7, 'Foundation', array['Art','Nature']::text[]) on conflict (id) do nothing;
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('6a846e85-5322-549b-8b65-a3354f59fe84', '408967ee-4d7f-5ffc-9e6d-f0423c582ae0', 'Zoya', 4, 'Foundation', array['Art','Animals']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Priya Nair', bio = 'Tara runs a tiny book club with her cousins and sketches everywhere we go.', interests = array['Reading','Art']::text[], looking_for = array['Learning groups','Swapping ideas']::text[], place = 'Kattankulathur', city = 'Chennai', country = 'India' where id = '6575cc14-4f05-5648-be31-26529bbf08d3';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('0501dcb4-00d4-5e9f-abdd-c44322d59d86', '6575cc14-4f05-5648-be31-26529bbf08d3', 'Tara', 11, 'Level A', array['Reading','Art']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Amit Deshmukh', bio = 'We cycle to the Kharghar hills most weekends. Veer would love friends who enjoy the outdoors.', interests = array['Sports','Nature']::text[], looking_for = array['Weekend outings','Playdates']::text[], place = 'Kharghar', city = 'Mumbai', country = 'India' where id = '16a60d62-4ca4-5b6a-b3fe-e918f198ef78';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('688ff33c-6248-551a-8c06-69e2e5abcb50', '16a60d62-4ca4-5b6a-b3fe-e918f198ef78', 'Veer', 9, 'Level A', array['Sports','Nature']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Pooja Kulkarni', bio = 'Anvi is learning Bharatanatyam and loves painting. We’d like to meet other creative families in Navi Mumbai.', interests = array['Music','Art']::text[], looking_for = array['Playdates','Learning groups']::text[], place = 'Navi Mumbai', city = 'Mumbai', country = 'India' where id = 'e1d1a811-f99f-52e0-aaa7-5eae3d60b109';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('520da135-051e-5d79-abd1-2d9b2ef5743b', 'e1d1a811-f99f-52e0-aaa7-5eae3d60b109', 'Anvi', 8, 'Level A', array['Music','Art']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Maria D’Souza', bio = 'Beach mornings, surf club and shell collecting. We would love to meet other homeschooling families nearby.', interests = array['Nature','Sports','Animals']::text[], looking_for = array['Weekend outings','Playdates']::text[], place = 'Panaji', city = 'Goa', country = 'India' where id = '68c74ac3-7b64-5939-821f-3ca1d1b679d6';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('e38d8a83-8f24-5eb3-80f3-1efd3ad0f662', '68c74ac3-7b64-5939-821f-3ca1d1b679d6', 'Liam', 9, 'Level A', array['Nature','Sports','Animals']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Rohan Naik', bio = 'Painting by the sea and ukulele on weekends. We would love to meet other homeschooling families nearby.', interests = array['Art','Music']::text[], looking_for = array['Playdates','Swapping ideas']::text[], place = 'Margao', city = 'Goa', country = 'India' where id = '39ce2038-957d-55e9-8f51-fb4e19a8a00a';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('2ef3eb7b-1f00-5c49-93ad-dedaaee22500', '39ce2038-957d-55e9-8f51-fb4e19a8a00a', 'Siya', 7, 'Foundation', array['Art','Music']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Anita Fernandes', bio = 'Library days, stargazing and a very full bookshelf. We would love to meet other homeschooling families nearby.', interests = array['Reading','Space']::text[], looking_for = array['Learning groups','Weekend outings']::text[], place = 'Calangute', city = 'Goa', country = 'India' where id = 'aac52d44-46c6-5483-8a5f-ac77a5a83a97';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('ad07b945-f390-52a8-8068-d1633e85fdd3', 'aac52d44-46c6-5483-8a5f-ac77a5a83a97', 'Noel', 12, 'Level B', array['Reading','Space']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Suresh Gowda', bio = 'Scratch, robotics kits and telescope nights. We would love to meet other homeschooling families nearby.', interests = array['Coding','Space']::text[], looking_for = array['Learning groups','Swapping ideas']::text[], place = 'Indiranagar', city = 'Bengaluru', country = 'India' where id = '8bffa290-7c09-5202-9d8d-35cb3e65b2f3';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('a572dac9-2edf-5812-9879-740646a9e9d2', '8bffa290-7c09-5202-9d8d-35cb3e65b2f3', 'Anika', 10, 'Level A', array['Coding','Space']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Lakshmi Rao', bio = 'Pet-sitting, clay and picture books. We would love to meet other homeschooling families nearby.', interests = array['Animals','Art','Reading']::text[], looking_for = array['Playdates','Weekend outings']::text[], place = 'Whitefield', city = 'Bengaluru', country = 'India' where id = '1d7792c4-c69b-516f-94d3-a1d9770fb28d';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('889d73da-f930-54eb-81e9-2eda4659f31c', '1d7792c4-c69b-516f-94d3-a1d9770fb28d', 'Vihaan', 6, 'Foundation', array['Animals','Art','Reading']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Neha Sharma', bio = 'Storytelling circles and piano practice. We would love to meet other homeschooling families nearby.', interests = array['Reading','Music']::text[], looking_for = array['Learning groups','Swapping ideas']::text[], place = 'Dwarka', city = 'Delhi', country = 'India' where id = '952a2cd5-d18c-5c43-bb6b-20d29626f0f1';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('88b5de0f-3232-53a9-ae37-ec8ad16376ff', '952a2cd5-d18c-5c43-bb6b-20d29626f0f1', 'Ira', 11, 'Level A', array['Reading','Music']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Vikram Singh', bio = 'Cycling, cricket and city-park picnics. We would love to meet other homeschooling families nearby.', interests = array['Sports','Nature']::text[], looking_for = array['Weekend outings','Playdates']::text[], place = 'Saket', city = 'Delhi', country = 'India' where id = '915ef936-ffed-5750-8f8e-ea9b39990702';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('ae74d679-c90a-534e-98f8-e5d3a39a456e', '915ef936-ffed-5750-8f8e-ea9b39990702', 'Kabir', 8, 'Level A', array['Sports','Nature']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Aditi Joshi', bio = 'Sketchbooks, Scratch games and rainy-day crafts. We would love to meet other homeschooling families nearby.', interests = array['Art','Coding']::text[], looking_for = array['Swapping ideas','Playdates']::text[], place = 'Koregaon Park', city = 'Pune', country = 'India' where id = '318eb2bf-f3d8-5a27-beca-574a7c9efa5d';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('7db646e8-d3f0-5c57-9e52-63e419e61d45', '318eb2bf-f3d8-5a27-beca-574a7c9efa5d', 'Myra', 9, 'Level A', array['Art','Coding']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Srinivas Reddy', bio = 'Python projects and badminton every evening. We would love to meet other homeschooling families nearby.', interests = array['Coding','Sports']::text[], looking_for = array['Learning groups','Weekend outings']::text[], place = 'Gachibowli', city = 'Hyderabad', country = 'India' where id = 'fe4090ce-1738-552e-b8b5-220dc6460846';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('6662d919-06ac-52e2-83ee-fd37d9b8af98', 'fe4090ce-1738-552e-b8b5-220dc6460846', 'Aditya', 13, 'Level B', array['Coding','Sports']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Emma Clarke', bio = 'Woodland walks and long library afternoons. We would love to meet other homeschooling families nearby.', interests = array['Nature','Reading']::text[], looking_for = array['Weekend outings','Swapping ideas']::text[], place = 'Hackney', city = 'London', country = 'United Kingdom' where id = 'b1c59747-9057-5a25-947e-2d8755eccabf';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('585a6f80-e38b-5cee-a8c9-c2f605960889', 'b1c59747-9057-5a25-947e-2d8755eccabf', 'Oliver', 8, 'Level A', array['Nature','Reading']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Wei Tan', bio = 'Violin lessons and planetarium visits. We would love to meet other homeschooling families nearby.', interests = array['Music','Space']::text[], looking_for = array['Playdates','Learning groups']::text[], place = 'Bishan', city = 'Singapore', country = 'Singapore' where id = '524b1322-726d-56ae-91c9-37810d4aeb2c';
insert into public.profile_children (id, parent_id, first_name, age, level, interests) values ('7e9e4654-c727-5b6b-a5a9-a6159b0d7070', '524b1322-726d-56ae-91c9-37810d4aeb2c', 'Mei', 7, 'Foundation', array['Music','Space']::text[]) on conflict (id) do nothing;
update public.profiles set display_name = 'Sunita Chauhan', bio = 'Sunita Chauhan runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = '81635a97-4c8e-5ce6-8c2c-790059a77342';
update public.profiles set display_name = 'Curious Minds Club', bio = 'Curious Minds Club runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = 'cf243320-8a1f-5f03-9dff-5ee02c878ace';
update public.profiles set display_name = 'Makers Circle', bio = 'Makers Circle runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = 'f020009d-adde-58d8-a9bd-2260cbe12748';
update public.profiles set display_name = 'Green Trails Club', bio = 'Green Trails Club runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = '3f116a67-1935-535a-806d-ec1bfad3e14b';
update public.profiles set display_name = 'Code Kids Chennai', bio = 'Code Kids Chennai runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = '5a22376b-4be5-59fc-8e87-bc4a7d9b2382';
update public.profiles set display_name = 'Priya Raman', bio = 'Priya Raman runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = 'fa729e5c-985e-53e0-8374-96665f3a71ab';
update public.profiles set display_name = 'Beat Street Studio', bio = 'Beat Street Studio runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = 'f2c3759d-03f8-5712-8365-453c854586db';
update public.profiles set display_name = 'Rohan Mehta', bio = 'Rohan Mehta runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = '0f168bcc-6ee6-5436-84c6-bb641e934cb3';
update public.profiles set display_name = 'Learn Together Online', bio = 'Learn Together Online runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = '4eb6d140-dfd3-5238-abe5-11d2a055fd64';
update public.profiles set display_name = 'Smash Academy', bio = 'Smash Academy runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = '0fd75f89-4563-5b9f-9157-f4e7dc4219dc';
update public.profiles set display_name = 'Anita Varghese', bio = 'Anita Varghese runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = 'f9516e30-fee3-5f81-b2e3-80d349e8b2e9';
update public.profiles set display_name = 'Asha Patel', bio = 'Asha Patel runs workshops and gatherings for homeschooling families.', place = 'Potheri', city = 'Chennai', is_discoverable = false where id = '7b16e01b-b275-54b2-bbde-98fe0864ee9c';

-- 3. Gatherings and workshops
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('1579a488-5b9e-5b43-a7d2-5f93a7d3ef81', '81635a97-4c8e-5ce6-8c2c-790059a77342', 'Sunita Chauhan', 'Workshop host', 'Habit Training', 'Study', 'Workshop',
  '2027-01-16T10:00:00+05:30', '2027-01-16T11:30:00+05:30', 'inPerson', 'SRM Nagar, Potheri', 'Potheri Community Hall
SRM Nagar, Potheri', 'India', 'Ages 8–14', 'required',
  'Build small routines that stick. A relaxed, hands-on morning of habit games and a simple plan to try at home.

Explore how everyday routines can support your child’s learning. Through habit games and shared ideas, think about the small steps your family can practise together. Bring your questions and leave with a simple routine to try at home.', '[]'::jsonb, 200, 'book', 'cover-habit')
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('ca85b658-abbc-5565-b3b1-15ace464c5f5', 'cf243320-8a1f-5f03-9dff-5ee02c878ace', 'Curious Minds Club', 'Workshop host', 'Little Scientists'' Lab', 'Study', 'Workshop',
  '2027-01-23T10:00:00+05:30', '2027-01-23T12:00:00+05:30', 'inPerson', 'Potheri', 'Community hall
Potheri', 'India', 'Ages 6–10', 'optional',
  'Big discoveries for little explorers. Join a hands-on science session built around curiosity and simple experiments you can repeat at home.

Encourage your child to ask questions, notice what changes and share what they discover. The focus is on exploring ideas together and making room for the next “why?” rather than rushing to an answer.', '[]'::jsonb, null, 'book', 'cover-science')
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('1e37498e-e0cd-550b-8db3-5664e897f92e', 'f020009d-adde-58d8-a9bd-2260cbe12748', 'Makers Circle', 'Workshop host', 'Clay & create', 'Art', 'Workshop',
  '2027-01-17T11:00:00+05:30', '2027-01-17T13:00:00+05:30', 'inPerson', 'Potheri', 'Studio 4
Potheri', 'India', 'Ages 12+', 'dropOffOnly',
  'Shape, press and paint your own clay pieces in a relaxed, hands-on workshop. All materials are provided.

Explore what you can make with your hands, try different shapes and give your creation its own personality. This session is a chance to experiment, enjoy the process and create something that feels like yours.', '[]'::jsonb, 350, 'paintpalette', 'cover-clay')
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('c1dc7fe7-b4d0-5c42-a3e7-16ca71eadce0', '3f116a67-1935-535a-806d-ec1bfad3e14b', 'Green Trails Club', 'Parent host', 'Nature explorers', 'Nature', 'Gathering',
  '2027-01-21T09:00:00+05:30', '2027-01-21T11:00:00+05:30', 'inPerson', 'Potheri', 'Riverside Park
Potheri', 'India', 'Family friendly', 'required',
  'Join us for a family-friendly walk and a little time discovering the world outside. Bring along the items your family needs for a comfortable outing.

Slow down, look closely and share what catches your child’s attention along the way. There is room for curious questions, small discoveries and getting to know other families while you explore together.', '[]'::jsonb, null, 'leaf', 'cover-nature')
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('1e7ca1ed-3dfa-5e67-b844-e3eb097ca09f', '5a22376b-4be5-59fc-8e87-bc4a7d9b2382', 'Code Kids Chennai', 'Parent host', 'Little Coders Meetup', 'Study', 'Gathering',
  '2027-01-30T16:00:00+05:30', '2027-01-30T17:30:00+05:30', 'inPerson', 'Guduvanchery', 'Library room 2
Guduvanchery', 'India', 'Ages 10+', 'dropOffOnly',
  'Show what you are building, swap ideas and try a new puzzle together at Little Coders Meetup. A gathering for curious learners who enjoy making things with code.

Bring your questions and the ideas you would like to explore. Share your approach, hear how others think through a problem and enjoy the process of building and learning alongside one another.', '[]'::jsonb, null, 'book', 'coder_kids')
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('a54adb4c-3b1a-51a8-95d3-b148f49189ed', 'fa729e5c-985e-53e0-8374-96665f3a71ab', 'Priya Raman', 'Parent host', 'Sketch & Colour Morning', 'Art', 'Gathering',
  '2027-01-23T10:00:00+05:30', '2027-01-23T12:00:00+05:30', 'inPerson', 'Guduvanchery', 'Library garden
Guduvanchery', 'India', 'Ages 5–12', 'optional',
  'Bring a sketchbook and join other families for a relaxed morning of drawing and colouring outdoors. Pencils and paints are shared.

There is no right or wrong here. Children draw what they see, swap ideas and enjoy making something together.', '[]'::jsonb, null, 'paintpalette', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('8f363283-eb9c-5ee5-bd34-e5e0d3d5ddb0', 'f2c3759d-03f8-5712-8365-453c854586db', 'Beat Street Studio', 'Workshop host', 'Rhythm & Drums Workshop', 'Music', 'Workshop',
  '2027-01-24T16:00:00+05:30', '2027-01-24T17:30:00+05:30', 'inPerson', 'Potheri', 'Music room
Potheri', 'India', 'Ages 7–14', 'dropOffOnly',
  'Learn simple beats, clapping patterns and group rhythms on hand drums. No experience needed, and instruments are provided.

By the end of the session the group plays a short piece together.', '[]'::jsonb, 300, 'music.note', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('2d773f99-521f-5cbb-b4df-476becb881fc', '0f168bcc-6ee6-5436-84c6-bb641e934cb3', 'Rohan Mehta', 'Parent host', 'Sunday Cricket & Games', 'Sports', 'Gathering',
  '2027-01-24T06:30:00+05:30', '2027-01-24T08:00:00+05:30', 'inPerson', 'Potheri', 'Municipal ground
Potheri', 'India', 'Ages 8–15', 'optional',
  'A friendly morning of cricket and relay games for homeschooled children. Teams are mixed by age so everyone gets a turn.

Bring water and a cap. Parents are welcome to cheer from the side.', '[]'::jsonb, null, 'figure.run', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('011bdf12-9558-5bb3-b562-e116804b561a', '4eb6d140-dfd3-5238-abe5-11d2a055fd64', 'Learn Together Online', 'Parent host', 'Maths Games Club', 'Study', 'Gathering',
  '2027-01-25T17:00:00+05:30', '2027-01-25T18:00:00+05:30', 'online', 'Online', 'https://meet.example.com/maths-games', 'India', 'Ages 8–13', 'optional',
  'An online hour of puzzles, number games and friendly challenges. Join from home with a pencil and paper.

Children work in small groups and share how they solved each puzzle.', '[]'::jsonb, null, 'book', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('edb99b6b-295b-5842-a703-9922b7316502', '3f116a67-1935-535a-806d-ec1bfad3e14b', 'Green Trails Club', 'Parent host', 'Pond Life Walk', 'Nature', 'Gathering',
  '2027-01-27T08:00:00+05:30', '2027-01-27T10:00:00+05:30', 'inPerson', 'Chengalpattu', 'Lake edge
Chengalpattu', 'India', 'Family friendly', 'required',
  'A slow walk around the lake to look for frogs, dragonflies and water plants. Bring a notebook to record what you find.

We stop often, so little legs are welcome.', '[]'::jsonb, null, 'leaf', 'PondLifeWalk')
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('1186f28a-fff1-5994-9ae3-0206d87cb693', 'f020009d-adde-58d8-a9bd-2260cbe12748', 'Makers Circle', 'Workshop host', 'Watercolour for Beginners', 'Art', 'Workshop',
  '2027-01-11T07:00:00+05:30', '2027-01-11T09:00:00+05:30', 'inPerson', 'Tambaram', 'Studio 2
Tambaram', 'India', 'Ages 9+', 'dropOffOnly',
  'Learn wet-on-wet washes, simple blending and how to paint a sky. Paper, paints and brushes are provided.

Everyone takes home a finished painting.', '[]'::jsonb, 400, 'paintpalette', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('753cccb5-c837-522d-9ba9-8266a0e28582', 'cf243320-8a1f-5f03-9dff-5ee02c878ace', 'Curious Minds Club', 'Workshop host', 'Science at Home: Kitchen Chemistry', 'Study', 'Workshop',
  '2027-02-01T11:00:00+05:30', '2027-02-01T12:30:00+05:30', 'online', 'Online', 'https://meet.example.com/kitchen-chemistry', 'India', 'Ages 6–11', 'required',
  'Try safe experiments with things you already have in the kitchen, guided live by a science teacher. A short list of items is shared after you register.

Children predict, test and talk about what they see.', '[]'::jsonb, 150, 'book', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('3006646f-38a6-57b7-b207-5bc93774e022', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', 'Meera Iyer', 'Parent host', 'Family Singalong', 'Music', 'Gathering',
  '2027-02-06T17:00:00+05:30', '2027-02-06T18:30:00+05:30', 'inPerson', 'Guduvanchery', 'Community hall
Guduvanchery', 'India', 'All ages', 'required',
  'Sing, clap and play along with simple instruments. Bring a favourite song to share if you like.

A gentle evening for families to meet and make music together.', '[]'::jsonb, null, 'music.note', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('02613ed8-4d4e-5c29-902f-696506b20064', '0fd75f89-4563-5b9f-9157-f4e7dc4219dc', 'Smash Academy', 'Workshop host', 'Badminton Skills Camp', 'Sports', 'Workshop',
  '2027-02-07T07:00:00+05:30', '2027-02-07T09:00:00+05:30', 'inPerson', 'Maraimalai Nagar', 'Indoor court
Maraimalai Nagar', 'India', 'Ages 8–14', 'dropOffOnly',
  'A coached session on grip, footwork and basic rallies, with short games at the end. Rackets are available to borrow.

Suitable for beginners.', '[]'::jsonb, 250, 'figure.run', 'badminton_skills')
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('b3c6d43b-4c3e-5c30-8589-061cc6ae8a19', 'f9516e30-fee3-5f81-b2e3-80d349e8b2e9', 'Anita Varghese', 'Parent host', 'Reading Circle: Short Stories', 'Study', 'Gathering',
  '2027-02-13T16:00:00+05:30', '2027-02-13T17:00:00+05:30', 'inPerson', 'Potheri', 'Library room 1
Potheri', 'India', 'Ages 7–12', 'optional',
  'Each child brings a short story or picks one from the shelf, reads a page aloud and talks about their favourite part.

A calm, friendly hour for readers of every level.', '[]'::jsonb, null, 'book', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('94e47cd6-58f3-58bb-a3d8-c822f9631516', '3f116a67-1935-535a-806d-ec1bfad3e14b', 'Green Trails Club', 'Parent host', 'Butterfly Garden Visit', 'Nature', 'Gathering',
  '2027-02-14T09:00:00+05:30', '2027-02-14T11:00:00+05:30', 'inPerson', 'Tambaram', 'Botanical garden
Tambaram', 'India', 'Family friendly', 'required',
  'Explore a garden full of butterflies and flowering plants. We learn to tell a few common species apart and sketch our favourites.

Wear a hat and bring water.', '[]'::jsonb, 100, 'leaf', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('c9720f6d-e8fb-5e02-a0bb-825cd0ed09b6', 'cf243320-8a1f-5f03-9dff-5ee02c878ace', 'Curious Minds Club', 'Workshop host', 'Mini Science Fair', 'Study', 'Gathering',
  '2026-12-27T10:00:00+05:30', '2026-12-27T13:00:00+05:30', 'inPerson', 'Potheri', 'Community Hall
Potheri', 'India', 'Ages 7–13', 'required',
  'A fun science fair where children presented their experiments, explored simple scientific concepts and learned from one another.', '[]'::jsonb, null, 'flask', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('f8ba6ddd-b14e-5336-b280-a3f984dcf56b', 'f020009d-adde-58d8-a9bd-2260cbe12748', 'Makers Circle', 'Workshop host', 'Creative Art & Craft Day', 'Art', 'Workshop',
  '2027-01-03T10:00:00+05:30', '2027-01-03T12:00:00+05:30', 'inPerson', 'Potheri', 'Studio 4
Potheri', 'India', 'Ages 6–12', 'optional',
  'A creative morning filled with painting, paper crafts and hands-on activities.', '[]'::jsonb, null, 'paintpalette', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('32632cbe-1995-5d1e-bcb3-7eb86257a727', '3f116a67-1935-535a-806d-ec1bfad3e14b', 'Green Trails Club', 'Parent host', 'Nature Discovery Walk', 'Nature', 'Gathering',
  '2027-01-11T07:00:00+05:30', '2027-01-11T09:00:00+05:30', 'inPerson', 'Potheri', 'Riverside Park
Potheri', 'India', 'Family friendly', 'required',
  'Families explored local plants, insects and birds during a guided nature walk.', '[]'::jsonb, null, 'leaf', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;
insert into public.events (id, host_id, host_name, host_role, title, category, kind, starts_at, ends_at, mode, locality,
  location, country, ages, parent_presence, about, faqs, price, symbol, cover_name)
values ('5b6a23b4-2195-5171-a3a9-d81becbdcc9f', '7b16e01b-b275-54b2-bbde-98fe0864ee9c', 'Asha Patel', 'Parent host', 'Backyard Bird Watch', 'Nature', 'Gathering',
  '2027-01-24T07:30:00+05:30', '2027-01-24T09:00:00+05:30', 'inPerson', 'Potheri', 'Lake View Park
Potheri', 'India', 'Ages 6–12', 'required',
  'An early-morning walk to spot and sketch local birds. We share binoculars and a simple bird checklist.

Take your time observing the birds around you and recording what you notice in your notebook. Families can compare discoveries, ask questions and enjoy a gentle start to the day outdoors. Check the FAQs below for what to bring and the rainy-day plan.', '[{"question": "What should we bring?", "answer": "Water, a hat and a notebook. Binoculars are shared, but bring your own if you have a pair."}, {"question": "What if it rains?", "answer": "We move to the community hall next door and look at bird photos and nests instead."}]'::jsonb, null, 'leaf', null)
on conflict (id) do update set title = excluded.title, about = excluded.about, location = excluded.location,
  locality = excluded.locality, ages = excluded.ages, faqs = excluded.faqs, host_name = excluded.host_name;

-- 4. Bookings by sample parents (so places show as taken) and questions to hosts
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1579a488-5b9e-5b43-a7d2-5f93a7d3ef81', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', '{"parentName": "Sara Patel", "email": "", "mobile": "", "childName": "Arya", "childAge": "13", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1579a488-5b9e-5b43-a7d2-5f93a7d3ef81', '68c5f3e7-b379-5775-9ecb-18a813561771', '{"parentName": "Daniel", "email": "", "mobile": "", "childName": "Leo", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('c3571480-8ae4-5e1a-a05a-c47c1cf73b06', '1579a488-5b9e-5b43-a7d2-5f93a7d3ef81', '4729c7fa-35ff-5641-8360-4e07a47d17fc', 'Rahul Menon', 'Can siblings come along?', 'Yes, younger siblings are welcome with a parent.', now() - interval '1 hours', now() - interval '2 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('ca85b658-abbc-5565-b3b1-15ace464c5f5', '6480f61c-d210-5f48-96f4-607ff0a81795', '{"parentName": "Sneha", "email": "", "mobile": "", "childName": "Noah", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('ca85b658-abbc-5565-b3b1-15ace464c5f5', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', '{"parentName": "Meera Iyer", "email": "", "mobile": "", "childName": "Kabir", "childAge": "10", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('ca85b658-abbc-5565-b3b1-15ace464c5f5', '4729c7fa-35ff-5641-8360-4e07a47d17fc', '{"parentName": "Rahul Menon", "email": "", "mobile": "", "childName": "Diya", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e37498e-e0cd-550b-8db3-5664e897f92e', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', '{"parentName": "Divya Raman", "email": "", "mobile": "", "childName": "Aarav", "childAge": "12", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e37498e-e0cd-550b-8db3-5664e897f92e', '02d3faa9-a9a8-5df2-ba4b-b853ebf492f3', '{"parentName": "Karthik Subramanian", "email": "", "mobile": "", "childName": "Isha", "childAge": "6", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e37498e-e0cd-550b-8db3-5664e897f92e', '8a232bc0-4432-5b24-89d8-4f4efc4bee98', '{"parentName": "Nisha Verma", "email": "", "mobile": "", "childName": "Rohan", "childAge": "14", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e37498e-e0cd-550b-8db3-5664e897f92e', '408967ee-4d7f-5ffc-9e6d-f0423c582ae0', '{"parentName": "Farah Khan", "email": "", "mobile": "", "childName": "Zaid", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('c1dc7fe7-b4d0-5c42-a3e7-16ca71eadce0', '408967ee-4d7f-5ffc-9e6d-f0423c582ae0', '{"parentName": "Farah Khan", "email": "", "mobile": "", "childName": "Zaid", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('c1dc7fe7-b4d0-5c42-a3e7-16ca71eadce0', '6575cc14-4f05-5648-be31-26529bbf08d3', '{"parentName": "Priya Nair", "email": "", "mobile": "", "childName": "Tara", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('c1dc7fe7-b4d0-5c42-a3e7-16ca71eadce0', '16a60d62-4ca4-5b6a-b3fe-e918f198ef78', '{"parentName": "Amit Deshmukh", "email": "", "mobile": "", "childName": "Veer", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('c1dc7fe7-b4d0-5c42-a3e7-16ca71eadce0', 'e1d1a811-f99f-52e0-aaa7-5eae3d60b109', '{"parentName": "Pooja Kulkarni", "email": "", "mobile": "", "childName": "Anvi", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('c1dc7fe7-b4d0-5c42-a3e7-16ca71eadce0', '68c74ac3-7b64-5939-821f-3ca1d1b679d6', '{"parentName": "Maria D’Souza", "email": "", "mobile": "", "childName": "Liam", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('8c43e8f1-3053-5e19-8e48-e8e7b53ecfd4', 'c1dc7fe7-b4d0-5c42-a3e7-16ca71eadce0', '8a232bc0-4432-5b24-89d8-4f4efc4bee98', 'Nisha Verma', 'Can siblings come along?', 'Yes, younger siblings are welcome with a parent.', now() - interval '1 hours', now() - interval '2 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e7ca1ed-3dfa-5e67-b844-e3eb097ca09f', 'e1d1a811-f99f-52e0-aaa7-5eae3d60b109', '{"parentName": "Pooja Kulkarni", "email": "", "mobile": "", "childName": "Anvi", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e7ca1ed-3dfa-5e67-b844-e3eb097ca09f', '68c74ac3-7b64-5939-821f-3ca1d1b679d6', '{"parentName": "Maria D’Souza", "email": "", "mobile": "", "childName": "Liam", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e7ca1ed-3dfa-5e67-b844-e3eb097ca09f', '39ce2038-957d-55e9-8f51-fb4e19a8a00a', '{"parentName": "Rohan Naik", "email": "", "mobile": "", "childName": "Siya", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e7ca1ed-3dfa-5e67-b844-e3eb097ca09f', 'aac52d44-46c6-5483-8a5f-ac77a5a83a97', '{"parentName": "Anita Fernandes", "email": "", "mobile": "", "childName": "Noel", "childAge": "12", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e7ca1ed-3dfa-5e67-b844-e3eb097ca09f', '8bffa290-7c09-5202-9d8d-35cb3e65b2f3', '{"parentName": "Suresh Gowda", "email": "", "mobile": "", "childName": "Anika", "childAge": "10", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1e7ca1ed-3dfa-5e67-b844-e3eb097ca09f', '1d7792c4-c69b-516f-94d3-a1d9770fb28d', '{"parentName": "Lakshmi Rao", "email": "", "mobile": "", "childName": "Vihaan", "childAge": "6", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('a54adb4c-3b1a-51a8-95d3-b148f49189ed', 'aac52d44-46c6-5483-8a5f-ac77a5a83a97', '{"parentName": "Anita Fernandes", "email": "", "mobile": "", "childName": "Noel", "childAge": "12", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('a54adb4c-3b1a-51a8-95d3-b148f49189ed', '8bffa290-7c09-5202-9d8d-35cb3e65b2f3', '{"parentName": "Suresh Gowda", "email": "", "mobile": "", "childName": "Anika", "childAge": "10", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('8f363283-eb9c-5ee5-bd34-e5e0d3d5ddb0', '952a2cd5-d18c-5c43-bb6b-20d29626f0f1', '{"parentName": "Neha Sharma", "email": "", "mobile": "", "childName": "Ira", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('8f363283-eb9c-5ee5-bd34-e5e0d3d5ddb0', '915ef936-ffed-5750-8f8e-ea9b39990702', '{"parentName": "Vikram Singh", "email": "", "mobile": "", "childName": "Kabir", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('8f363283-eb9c-5ee5-bd34-e5e0d3d5ddb0', '318eb2bf-f3d8-5a27-beca-574a7c9efa5d', '{"parentName": "Aditi Joshi", "email": "", "mobile": "", "childName": "Myra", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('cd614c5e-3035-516e-8a73-9de809aaa541', '8f363283-eb9c-5ee5-bd34-e5e0d3d5ddb0', '16a60d62-4ca4-5b6a-b3fe-e918f198ef78', 'Amit Deshmukh', 'Can siblings come along?', 'Yes, younger siblings are welcome with a parent.', now() - interval '1 hours', now() - interval '2 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('2d773f99-521f-5cbb-b4df-476becb881fc', 'fe4090ce-1738-552e-b8b5-220dc6460846', '{"parentName": "Srinivas Reddy", "email": "", "mobile": "", "childName": "Aditya", "childAge": "13", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('2d773f99-521f-5cbb-b4df-476becb881fc', 'b1c59747-9057-5a25-947e-2d8755eccabf', '{"parentName": "Emma Clarke", "email": "", "mobile": "", "childName": "Oliver", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('2d773f99-521f-5cbb-b4df-476becb881fc', '524b1322-726d-56ae-91c9-37810d4aeb2c', '{"parentName": "Wei Tan", "email": "", "mobile": "", "childName": "Mei", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('2d773f99-521f-5cbb-b4df-476becb881fc', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', '{"parentName": "Sara Patel", "email": "", "mobile": "", "childName": "Arya", "childAge": "13", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('011bdf12-9558-5bb3-b562-e116804b561a', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', '{"parentName": "Sara Patel", "email": "", "mobile": "", "childName": "Arya", "childAge": "13", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('011bdf12-9558-5bb3-b562-e116804b561a', '68c5f3e7-b379-5775-9ecb-18a813561771', '{"parentName": "Daniel", "email": "", "mobile": "", "childName": "Leo", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('011bdf12-9558-5bb3-b562-e116804b561a', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', '{"parentName": "Preeti", "email": "", "mobile": "", "childName": "Ananya", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('011bdf12-9558-5bb3-b562-e116804b561a', '6480f61c-d210-5f48-96f4-607ff0a81795', '{"parentName": "Sneha", "email": "", "mobile": "", "childName": "Noah", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('011bdf12-9558-5bb3-b562-e116804b561a', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', '{"parentName": "Meera Iyer", "email": "", "mobile": "", "childName": "Kabir", "childAge": "10", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('edb99b6b-295b-5842-a703-9922b7316502', '6480f61c-d210-5f48-96f4-607ff0a81795', '{"parentName": "Sneha", "email": "", "mobile": "", "childName": "Noah", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('edb99b6b-295b-5842-a703-9922b7316502', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', '{"parentName": "Meera Iyer", "email": "", "mobile": "", "childName": "Kabir", "childAge": "10", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('edb99b6b-295b-5842-a703-9922b7316502', '4729c7fa-35ff-5641-8360-4e07a47d17fc', '{"parentName": "Rahul Menon", "email": "", "mobile": "", "childName": "Diya", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('edb99b6b-295b-5842-a703-9922b7316502', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', '{"parentName": "Divya Raman", "email": "", "mobile": "", "childName": "Aarav", "childAge": "12", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('edb99b6b-295b-5842-a703-9922b7316502', '02d3faa9-a9a8-5df2-ba4b-b853ebf492f3', '{"parentName": "Karthik Subramanian", "email": "", "mobile": "", "childName": "Isha", "childAge": "6", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('edb99b6b-295b-5842-a703-9922b7316502', '8a232bc0-4432-5b24-89d8-4f4efc4bee98', '{"parentName": "Nisha Verma", "email": "", "mobile": "", "childName": "Rohan", "childAge": "14", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('05242156-7f2b-5c98-b02f-0574d69388fb', 'edb99b6b-295b-5842-a703-9922b7316502', '39ce2038-957d-55e9-8f51-fb4e19a8a00a', 'Rohan Naik', 'Can siblings come along?', 'Yes, younger siblings are welcome with a parent.', now() - interval '1 hours', now() - interval '2 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1186f28a-fff1-5994-9ae3-0206d87cb693', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', '{"parentName": "Divya Raman", "email": "", "mobile": "", "childName": "Aarav", "childAge": "12", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('1186f28a-fff1-5994-9ae3-0206d87cb693', '02d3faa9-a9a8-5df2-ba4b-b853ebf492f3', '{"parentName": "Karthik Subramanian", "email": "", "mobile": "", "childName": "Isha", "childAge": "6", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('753cccb5-c837-522d-9ba9-8266a0e28582', '408967ee-4d7f-5ffc-9e6d-f0423c582ae0', '{"parentName": "Farah Khan", "email": "", "mobile": "", "childName": "Zaid", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('753cccb5-c837-522d-9ba9-8266a0e28582', '6575cc14-4f05-5648-be31-26529bbf08d3', '{"parentName": "Priya Nair", "email": "", "mobile": "", "childName": "Tara", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('753cccb5-c837-522d-9ba9-8266a0e28582', '16a60d62-4ca4-5b6a-b3fe-e918f198ef78', '{"parentName": "Amit Deshmukh", "email": "", "mobile": "", "childName": "Veer", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('3006646f-38a6-57b7-b207-5bc93774e022', 'e1d1a811-f99f-52e0-aaa7-5eae3d60b109', '{"parentName": "Pooja Kulkarni", "email": "", "mobile": "", "childName": "Anvi", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('3006646f-38a6-57b7-b207-5bc93774e022', '68c74ac3-7b64-5939-821f-3ca1d1b679d6', '{"parentName": "Maria D’Souza", "email": "", "mobile": "", "childName": "Liam", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('3006646f-38a6-57b7-b207-5bc93774e022', '39ce2038-957d-55e9-8f51-fb4e19a8a00a', '{"parentName": "Rohan Naik", "email": "", "mobile": "", "childName": "Siya", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('3006646f-38a6-57b7-b207-5bc93774e022', 'aac52d44-46c6-5483-8a5f-ac77a5a83a97', '{"parentName": "Anita Fernandes", "email": "", "mobile": "", "childName": "Noel", "childAge": "12", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('410070ce-a192-5d54-8bed-f8f76846cc4e', '3006646f-38a6-57b7-b207-5bc93774e022', '1d7792c4-c69b-516f-94d3-a1d9770fb28d', 'Lakshmi Rao', 'Can siblings come along?', 'Yes, younger siblings are welcome with a parent.', now() - interval '1 hours', now() - interval '2 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('02613ed8-4d4e-5c29-902f-696506b20064', 'aac52d44-46c6-5483-8a5f-ac77a5a83a97', '{"parentName": "Anita Fernandes", "email": "", "mobile": "", "childName": "Noel", "childAge": "12", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('02613ed8-4d4e-5c29-902f-696506b20064', '8bffa290-7c09-5202-9d8d-35cb3e65b2f3', '{"parentName": "Suresh Gowda", "email": "", "mobile": "", "childName": "Anika", "childAge": "10", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('02613ed8-4d4e-5c29-902f-696506b20064', '1d7792c4-c69b-516f-94d3-a1d9770fb28d', '{"parentName": "Lakshmi Rao", "email": "", "mobile": "", "childName": "Vihaan", "childAge": "6", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('02613ed8-4d4e-5c29-902f-696506b20064', '952a2cd5-d18c-5c43-bb6b-20d29626f0f1', '{"parentName": "Neha Sharma", "email": "", "mobile": "", "childName": "Ira", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('02613ed8-4d4e-5c29-902f-696506b20064', '915ef936-ffed-5750-8f8e-ea9b39990702', '{"parentName": "Vikram Singh", "email": "", "mobile": "", "childName": "Kabir", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('b3c6d43b-4c3e-5c30-8589-061cc6ae8a19', '952a2cd5-d18c-5c43-bb6b-20d29626f0f1', '{"parentName": "Neha Sharma", "email": "", "mobile": "", "childName": "Ira", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('b3c6d43b-4c3e-5c30-8589-061cc6ae8a19', '915ef936-ffed-5750-8f8e-ea9b39990702', '{"parentName": "Vikram Singh", "email": "", "mobile": "", "childName": "Kabir", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('b3c6d43b-4c3e-5c30-8589-061cc6ae8a19', '318eb2bf-f3d8-5a27-beca-574a7c9efa5d', '{"parentName": "Aditi Joshi", "email": "", "mobile": "", "childName": "Myra", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('b3c6d43b-4c3e-5c30-8589-061cc6ae8a19', 'fe4090ce-1738-552e-b8b5-220dc6460846', '{"parentName": "Srinivas Reddy", "email": "", "mobile": "", "childName": "Aditya", "childAge": "13", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('b3c6d43b-4c3e-5c30-8589-061cc6ae8a19', 'b1c59747-9057-5a25-947e-2d8755eccabf', '{"parentName": "Emma Clarke", "email": "", "mobile": "", "childName": "Oliver", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('b3c6d43b-4c3e-5c30-8589-061cc6ae8a19', '524b1322-726d-56ae-91c9-37810d4aeb2c', '{"parentName": "Wei Tan", "email": "", "mobile": "", "childName": "Mei", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('94e47cd6-58f3-58bb-a3d8-c822f9631516', 'fe4090ce-1738-552e-b8b5-220dc6460846', '{"parentName": "Srinivas Reddy", "email": "", "mobile": "", "childName": "Aditya", "childAge": "13", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('94e47cd6-58f3-58bb-a3d8-c822f9631516', 'b1c59747-9057-5a25-947e-2d8755eccabf', '{"parentName": "Emma Clarke", "email": "", "mobile": "", "childName": "Oliver", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('492349aa-cde1-5101-9517-b8c2fd357f60', '94e47cd6-58f3-58bb-a3d8-c822f9631516', '318eb2bf-f3d8-5a27-beca-574a7c9efa5d', 'Aditi Joshi', 'Can siblings come along?', 'Yes, younger siblings are welcome with a parent.', now() - interval '1 hours', now() - interval '2 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('c9720f6d-e8fb-5e02-a0bb-825cd0ed09b6', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', '{"parentName": "Sara Patel", "email": "", "mobile": "", "childName": "Arya", "childAge": "13", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('c9720f6d-e8fb-5e02-a0bb-825cd0ed09b6', '68c5f3e7-b379-5775-9ecb-18a813561771', '{"parentName": "Daniel", "email": "", "mobile": "", "childName": "Leo", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('c9720f6d-e8fb-5e02-a0bb-825cd0ed09b6', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', '{"parentName": "Preeti", "email": "", "mobile": "", "childName": "Ananya", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('f8ba6ddd-b14e-5336-b280-a3f984dcf56b', '6480f61c-d210-5f48-96f4-607ff0a81795', '{"parentName": "Sneha", "email": "", "mobile": "", "childName": "Noah", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('f8ba6ddd-b14e-5336-b280-a3f984dcf56b', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', '{"parentName": "Meera Iyer", "email": "", "mobile": "", "childName": "Kabir", "childAge": "10", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('f8ba6ddd-b14e-5336-b280-a3f984dcf56b', '4729c7fa-35ff-5641-8360-4e07a47d17fc', '{"parentName": "Rahul Menon", "email": "", "mobile": "", "childName": "Diya", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('f8ba6ddd-b14e-5336-b280-a3f984dcf56b', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', '{"parentName": "Divya Raman", "email": "", "mobile": "", "childName": "Aarav", "childAge": "12", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('32632cbe-1995-5d1e-bcb3-7eb86257a727', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', '{"parentName": "Divya Raman", "email": "", "mobile": "", "childName": "Aarav", "childAge": "12", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('32632cbe-1995-5d1e-bcb3-7eb86257a727', '02d3faa9-a9a8-5df2-ba4b-b853ebf492f3', '{"parentName": "Karthik Subramanian", "email": "", "mobile": "", "childName": "Isha", "childAge": "6", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('32632cbe-1995-5d1e-bcb3-7eb86257a727', '8a232bc0-4432-5b24-89d8-4f4efc4bee98', '{"parentName": "Nisha Verma", "email": "", "mobile": "", "childName": "Rohan", "childAge": "14", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('32632cbe-1995-5d1e-bcb3-7eb86257a727', '408967ee-4d7f-5ffc-9e6d-f0423c582ae0', '{"parentName": "Farah Khan", "email": "", "mobile": "", "childName": "Zaid", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('32632cbe-1995-5d1e-bcb3-7eb86257a727', '6575cc14-4f05-5648-be31-26529bbf08d3', '{"parentName": "Priya Nair", "email": "", "mobile": "", "childName": "Tara", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('c561d1ab-5962-5efb-bbe7-9c6abb200780', '32632cbe-1995-5d1e-bcb3-7eb86257a727', '524b1322-726d-56ae-91c9-37810d4aeb2c', 'Wei Tan', 'Can siblings come along?', 'Yes, younger siblings are welcome with a parent.', now() - interval '1 hours', now() - interval '2 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('5b6a23b4-2195-5171-a3a9-d81becbdcc9f', '408967ee-4d7f-5ffc-9e6d-f0423c582ae0', '{"parentName": "Farah Khan", "email": "", "mobile": "", "childName": "Zaid", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('5b6a23b4-2195-5171-a3a9-d81becbdcc9f', '6575cc14-4f05-5648-be31-26529bbf08d3', '{"parentName": "Priya Nair", "email": "", "mobile": "", "childName": "Tara", "childAge": "11", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('5b6a23b4-2195-5171-a3a9-d81becbdcc9f', '16a60d62-4ca4-5b6a-b3fe-e918f198ef78', '{"parentName": "Amit Deshmukh", "email": "", "mobile": "", "childName": "Veer", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('5b6a23b4-2195-5171-a3a9-d81becbdcc9f', 'e1d1a811-f99f-52e0-aaa7-5eae3d60b109', '{"parentName": "Pooja Kulkarni", "email": "", "mobile": "", "childName": "Anvi", "childAge": "8", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('5b6a23b4-2195-5171-a3a9-d81becbdcc9f', '68c74ac3-7b64-5939-821f-3ca1d1b679d6', '{"parentName": "Maria D’Souza", "email": "", "mobile": "", "childName": "Liam", "childAge": "9", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_bookings (event_id, parent_id, registrant, places, accompanying) values ('5b6a23b4-2195-5171-a3a9-d81becbdcc9f', '39ce2038-957d-55e9-8f51-fb4e19a8a00a', '{"parentName": "Rohan Naik", "email": "", "mobile": "", "childName": "Siya", "childAge": "7", "notes": ""}'::jsonb, 1, true) on conflict (event_id, parent_id) do nothing;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('f5614186-3623-54b3-9133-29ed03b8e146', '5b6a23b4-2195-5171-a3a9-d81becbdcc9f', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', 'Sara Patel', 'Is the walk suitable for a 5 year old?', null, null, now() - interval '2 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('4f49ce45-7be4-5252-8448-dd5ec0ad171d', '5b6a23b4-2195-5171-a3a9-d81becbdcc9f', '68c5f3e7-b379-5775-9ecb-18a813561771', 'Daniel', 'Is there parking near the park entrance?', null, null, now() - interval '3 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;
insert into public.event_questions (id, event_id, asker_id, asker_name, question, answer, answered_at, created_at) values ('38085620-0900-574a-944a-3050886be98d', '5b6a23b4-2195-5171-a3a9-d81becbdcc9f', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'Preeti', 'Do we need to register siblings separately?', 'No, one registration covers siblings. Just add their names in the notes.', now() - interval '3 hours', now() - interval '4 days') on conflict (id) do update set question = excluded.question, answer = excluded.answer;

-- 5. Sample parents connected to each other, with past chats
insert into public.connections (requester_id, addressee_id, status) values ('2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', '68c5f3e7-b379-5775-9ecb-18a813561771', 'accepted') on conflict do nothing;
insert into public.chat_threads (id, created_by, is_group, created_at) values ('2d63bb0a-c873-52ff-8574-16c65ed078d2', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', false, now() - interval '2 days') on conflict (id) do nothing;
insert into public.chat_members (thread_id, member_id, last_read_at) values ('2d63bb0a-c873-52ff-8574-16c65ed078d2', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', now()), ('2d63bb0a-c873-52ff-8574-16c65ed078d2', '68c5f3e7-b379-5775-9ecb-18a813561771', now()) on conflict do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('770a14c7-730b-5ed0-878b-dd6afc59eab8', '2d63bb0a-c873-52ff-8574-16c65ed078d2', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', 'Hi! Saw you''re nearby too. How are your mornings going?', now() - interval '2 days' + interval '0 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('bbef33c1-7821-523d-891b-117bc505b14b', '2d63bb0a-c873-52ff-8574-16c65ed078d2', '68c5f3e7-b379-5775-9ecb-18a813561771', 'Slowly finding a rhythm 😊 We start with reading after breakfast.', now() - interval '2 days' + interval '17 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('914f585a-4de7-5979-ae77-bd5b15e302a0', '2d63bb0a-c873-52ff-8574-16c65ed078d2', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', 'Same here. Want to do a park day this week?', now() - interval '2 days' + interval '34 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('2e70217b-ae93-552a-9ded-90742955ab7e', '2d63bb0a-c873-52ff-8574-16c65ed078d2', '68c5f3e7-b379-5775-9ecb-18a813561771', 'Yes please! Thursday 4pm at Lake View Park?', now() - interval '2 days' + interval '51 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('d409ffe7-1e72-59d2-86e4-b0fa0fa8c6a3', '2d63bb0a-c873-52ff-8574-16c65ed078d2', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', 'Perfect, see you there 👍', now() - interval '2 days' + interval '68 minutes') on conflict (id) do nothing;
insert into public.connections (requester_id, addressee_id, status) values ('2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'accepted') on conflict do nothing;
insert into public.chat_threads (id, created_by, is_group, created_at) values ('cc659202-8338-583a-b64d-9cbf92a291e3', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', false, now() - interval '3 days') on conflict (id) do nothing;
insert into public.chat_members (thread_id, member_id, last_read_at) values ('cc659202-8338-583a-b64d-9cbf92a291e3', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', now()), ('cc659202-8338-583a-b64d-9cbf92a291e3', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', now()) on conflict do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('e1acaf78-a348-5e76-9541-b0280fed241a', 'cc659202-8338-583a-b64d-9cbf92a291e3', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', 'Do you have a good book list for 10 year olds?', now() - interval '3 days' + interval '0 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('78759b06-d02e-535d-a339-b344808d314d', 'cc659202-8338-583a-b64d-9cbf92a291e3', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'Yes! I''ll send our list tonight.', now() - interval '3 days' + interval '17 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('5bbbe2dd-0538-5d4b-a011-866d86c62fe6', 'cc659202-8338-583a-b64d-9cbf92a291e3', '2f3eeca4-513e-54c1-8fbd-ac5b5d650df5', 'Thank you so much 🙏', now() - interval '3 days' + interval '34 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('0aa4f729-294e-579e-ae5e-16974c135699', 'cc659202-8338-583a-b64d-9cbf92a291e3', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'Sent! The first three were big hits.', now() - interval '3 days' + interval '51 minutes') on conflict (id) do nothing;
insert into public.connections (requester_id, addressee_id, status) values ('68c5f3e7-b379-5775-9ecb-18a813561771', '6480f61c-d210-5f48-96f4-607ff0a81795', 'accepted') on conflict do nothing;
insert into public.chat_threads (id, created_by, is_group, created_at) values ('95941bda-6a48-5b0d-9894-6cc3aac6f032', '68c5f3e7-b379-5775-9ecb-18a813561771', false, now() - interval '4 days') on conflict (id) do nothing;
insert into public.chat_members (thread_id, member_id, last_read_at) values ('95941bda-6a48-5b0d-9894-6cc3aac6f032', '68c5f3e7-b379-5775-9ecb-18a813561771', now()), ('95941bda-6a48-5b0d-9894-6cc3aac6f032', '6480f61c-d210-5f48-96f4-607ff0a81795', now()) on conflict do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('58260c69-75e0-5a58-9e59-a578b71963c8', '95941bda-6a48-5b0d-9894-6cc3aac6f032', '68c5f3e7-b379-5775-9ecb-18a813561771', 'Are you going to the Nature explorers walk?', now() - interval '4 days' + interval '0 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('5f1a9c8d-00b6-5de1-addc-a5e00892a8fa', '95941bda-6a48-5b0d-9894-6cc3aac6f032', '6480f61c-d210-5f48-96f4-607ff0a81795', 'We booked yesterday. You?', now() - interval '4 days' + interval '17 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('e79f21a9-a07c-5cf7-a1a9-871422a29e54', '95941bda-6a48-5b0d-9894-6cc3aac6f032', '68c5f3e7-b379-5775-9ecb-18a813561771', 'Just booked too. Kids will love it!', now() - interval '4 days' + interval '34 minutes') on conflict (id) do nothing;
insert into public.connections (requester_id, addressee_id, status) values ('2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', 'accepted') on conflict do nothing;
insert into public.chat_threads (id, created_by, is_group, created_at) values ('0d02f84a-4748-59c7-940a-401b599e5cfd', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', false, now() - interval '5 days') on conflict (id) do nothing;
insert into public.chat_members (thread_id, member_id, last_read_at) values ('0d02f84a-4748-59c7-940a-401b599e5cfd', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', now()), ('0d02f84a-4748-59c7-940a-401b599e5cfd', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', now()) on conflict do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('337cfc81-15c4-55a9-93ac-d79c784b0aea', '0d02f84a-4748-59c7-940a-401b599e5cfd', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'Hi! Saw you''re nearby too. How are your mornings going?', now() - interval '5 days' + interval '0 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('b421b154-bf61-5d16-92b4-9768f9f2d46d', '0d02f84a-4748-59c7-940a-401b599e5cfd', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', 'Slowly finding a rhythm 😊 We start with reading after breakfast.', now() - interval '5 days' + interval '17 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('fe211021-0cd0-51df-9d09-651ca423e977', '0d02f84a-4748-59c7-940a-401b599e5cfd', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'Same here. Want to do a park day this week?', now() - interval '5 days' + interval '34 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('eceb7081-4ea9-5335-b447-e2af43643377', '0d02f84a-4748-59c7-940a-401b599e5cfd', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', 'Yes please! Thursday 4pm at Lake View Park?', now() - interval '5 days' + interval '51 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('7bb5d55c-e0dc-5a89-9c3c-370089b9362a', '0d02f84a-4748-59c7-940a-401b599e5cfd', '2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e', 'Perfect, see you there 👍', now() - interval '5 days' + interval '68 minutes') on conflict (id) do nothing;
insert into public.connections (requester_id, addressee_id, status) values ('6480f61c-d210-5f48-96f4-607ff0a81795', '4729c7fa-35ff-5641-8360-4e07a47d17fc', 'accepted') on conflict do nothing;
insert into public.chat_threads (id, created_by, is_group, created_at) values ('45e2c044-c07f-557c-bf07-378763a2b99c', '6480f61c-d210-5f48-96f4-607ff0a81795', false, now() - interval '6 days') on conflict (id) do nothing;
insert into public.chat_members (thread_id, member_id, last_read_at) values ('45e2c044-c07f-557c-bf07-378763a2b99c', '6480f61c-d210-5f48-96f4-607ff0a81795', now()), ('45e2c044-c07f-557c-bf07-378763a2b99c', '4729c7fa-35ff-5641-8360-4e07a47d17fc', now()) on conflict do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('a1115a00-7d51-53ef-b8dd-934a60076981', '45e2c044-c07f-557c-bf07-378763a2b99c', '6480f61c-d210-5f48-96f4-607ff0a81795', 'Do you have a good book list for 10 year olds?', now() - interval '6 days' + interval '0 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('2c29758c-4385-5b94-8b79-870e15a30bb5', '45e2c044-c07f-557c-bf07-378763a2b99c', '4729c7fa-35ff-5641-8360-4e07a47d17fc', 'Yes! I''ll send our list tonight.', now() - interval '6 days' + interval '17 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('ab93cd81-d853-5424-8005-a863e439a251', '45e2c044-c07f-557c-bf07-378763a2b99c', '6480f61c-d210-5f48-96f4-607ff0a81795', 'Thank you so much 🙏', now() - interval '6 days' + interval '34 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('2eb888c4-d658-50b7-bd3a-90648aecec8e', '45e2c044-c07f-557c-bf07-378763a2b99c', '4729c7fa-35ff-5641-8360-4e07a47d17fc', 'Sent! The first three were big hits.', now() - interval '6 days' + interval '51 minutes') on conflict (id) do nothing;
insert into public.connections (requester_id, addressee_id, status) values ('d8b60ff1-4d91-573d-849f-fbae159d6ff8', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', 'accepted') on conflict do nothing;
insert into public.chat_threads (id, created_by, is_group, created_at) values ('8caa85d2-f9cb-5ba4-bb7d-d48b56f466d7', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', false, now() - interval '7 days') on conflict (id) do nothing;
insert into public.chat_members (thread_id, member_id, last_read_at) values ('8caa85d2-f9cb-5ba4-bb7d-d48b56f466d7', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', now()), ('8caa85d2-f9cb-5ba4-bb7d-d48b56f466d7', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', now()) on conflict do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('99542f56-4830-5d65-961b-f9557432928c', '8caa85d2-f9cb-5ba4-bb7d-d48b56f466d7', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', 'Are you going to the Nature explorers walk?', now() - interval '7 days' + interval '0 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('402baf6d-edae-53f6-89a5-95027392f4b0', '8caa85d2-f9cb-5ba4-bb7d-d48b56f466d7', 'a35b1ca8-79a4-5f6f-aa9a-75c3ff7067b9', 'We booked yesterday. You?', now() - interval '7 days' + interval '17 minutes') on conflict (id) do nothing;
insert into public.chat_messages (id, thread_id, sender_id, body, created_at) values ('342d5ccc-2b1b-5c17-a5a7-ea4329c54188', '8caa85d2-f9cb-5ba4-bb7d-d48b56f466d7', 'd8b60ff1-4d91-573d-849f-fbae159d6ff8', 'Just booked too. Kids will love it!', now() - interval '7 days' + interval '34 minutes') on conflict (id) do nothing;

-- 6. Every real account (not a sample one): connected to sample parents, with past chats, and a request to answer.
do $$
declare
  me record;
  other record;
  friends uuid[] := array['2f3eeca4-513e-54c1-8fbd-ac5b5d650df5','68c5f3e7-b379-5775-9ecb-18a813561771','2eb4f1f0-3300-5b00-89d8-0a7b4d7bf30e','6480f61c-d210-5f48-96f4-607ff0a81795']::uuid[];
  asker uuid := 'd8b60ff1-4d91-573d-849f-fbae159d6ff8';
  f uuid;
  t uuid;
  n int;
  msgs text[][] := array[
    array['Hi! Welcome to Learnook 😊', 'Thanks! Happy to be here.', 'We do a science morning on Fridays if you''d like to join.', 'That sounds lovely, count us in!'],
    array['Hello! Our kids are about the same age.', 'Oh nice! What are you working on this week?', 'Fractions with pizza slices 🍕', 'Ha! We might borrow that idea.'],
    array['Are you going to any gatherings this month?', 'Thinking about the bird watch. You?', 'Yes! See you there 🐦', 'Great, see you!'],
    array['Thanks for the book list!', 'Anytime. Let me know how it goes.', 'The first one was a hit 📚', 'So glad!']];
begin
  for me in select u.id from auth.users u join public.profiles p on p.id = u.id
            where u.email not like '%@sample.learnook.test' loop
    n := 0;
    foreach f in array friends loop
      n := n + 1;
      insert into public.connections (requester_id, addressee_id, status) values (f, me.id, 'accepted')
        on conflict do nothing;
      update public.connections set status = 'accepted'
        where (requester_id = f and addressee_id = me.id) or (requester_id = me.id and addressee_id = f);
      if n > 3 then continue; end if;      -- the fourth friend has no chat yet, so a new one can be started
      select m1.thread_id into t from public.chat_members m1
        join public.chat_members m2 on m2.thread_id = m1.thread_id and m2.member_id = f
        join public.chat_threads th on th.id = m1.thread_id and not th.is_group
        where m1.member_id = me.id limit 1;
      if t is null then
        insert into public.chat_threads (created_by, is_group, created_at) values (f, false, now() - interval '5 days')
          returning id into t;
        insert into public.chat_members (thread_id, member_id, last_read_at)
          values (t, f, now()), (t, me.id, now() - interval '3 days');
      end if;
      if not exists (select 1 from public.chat_messages where thread_id = t) then
        for k in 1..4 loop
          insert into public.chat_messages (thread_id, sender_id, body, created_at)
          values (t, case when k % 2 = 1 then f else me.id end, msgs[n][k],
                  now() - interval '1 day' * (n + 1) + interval '20 minutes' * k);
        end loop;
      end if;
      t := null;
    end loop;
    -- A request waiting to be accepted.
    insert into public.connections (requester_id, addressee_id, status) values (asker, me.id, 'pending')
      on conflict do nothing;

    -- Real accounts already connected to each other: a past chat between them.
    for other in select case when c.requester_id = me.id then c.addressee_id else c.requester_id end as id
                 from public.connections c
                 join auth.users u2 on u2.id = case when c.requester_id = me.id then c.addressee_id else c.requester_id end
                 where c.status = 'accepted' and (c.requester_id = me.id or c.addressee_id = me.id)
                   and u2.email not like '%@sample.learnook.test' and u2.id > me.id loop
      select m1.thread_id into t from public.chat_members m1
        join public.chat_members m2 on m2.thread_id = m1.thread_id and m2.member_id = other.id
        join public.chat_threads th on th.id = m1.thread_id and not th.is_group
        where m1.member_id = me.id limit 1;
      if t is null then
        insert into public.chat_threads (created_by, is_group, created_at) values (me.id, false, now() - interval '6 days')
          returning id into t;
        insert into public.chat_members (thread_id, member_id) values (t, me.id), (t, other.id);
      end if;
      -- Older messages, before anything already sent, so the conversation reads in order.
      if not exists (select 1 from public.chat_messages where thread_id = t and created_at < now() - interval '2 days') then
        insert into public.chat_messages (thread_id, sender_id, body, created_at) values
          (t, me.id,    'Hi! So glad we connected on Learnook 😊',                         now() - interval '6 days'),
          (t, other.id, 'Me too! How is your little one finding the new routine?',          now() - interval '6 days' + interval '12 minutes'),
          (t, me.id,    'Much better this week. Mornings for reading, afternoons outside.',  now() - interval '6 days' + interval '30 minutes'),
          (t, other.id, 'That sounds lovely. We should plan a park day together.',          now() - interval '5 days'),
          (t, me.id,    'Yes! Saturday morning works for us.',                              now() - interval '5 days' + interval '8 minutes'),
          (t, other.id, 'Saturday it is. I''ll bring snacks 🍎',                             now() - interval '5 days' + interval '15 minutes'),
          (t, me.id,    'Did you see the Little Scientists'' Lab on Gather?',                now() - interval '3 days'),
          (t, other.id, 'Just booked it! Shall we go together?',                            now() - interval '3 days' + interval '20 minutes'),
          (t, me.id,    'Perfect, see you there 👍',                                        now() - interval '3 days' + interval '25 minutes');
        update public.chat_threads set last_message_at = (select max(created_at) from public.chat_messages where thread_id = t)
          where id = t;
      end if;
      t := null;
    end loop;
  end loop;
end $$;

-- 7. Repair: text from an earlier paste that came through scrambled (’ showed as ‚Äô, 😊 as üòä).
update public.profiles set display_name = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(display_name, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'), bio = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(bio, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“') where display_name ~ '[Äü√]' or bio ~ '[Äü√]';
update public.profile_children set first_name = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(first_name, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'), level = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(level, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“') where first_name ~ '[Äü√]' or level ~ '[Äü√]';
update public.events set title = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(title, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'), about = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(about, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'), location = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(location, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'), locality = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(locality, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'), ages = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(ages, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'), host_name = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(host_name, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“') where title ~ '[Äü√]' or about ~ '[Äü√]' or location ~ '[Äü√]' or locality ~ '[Äü√]' or ages ~ '[Äü√]' or host_name ~ '[Äü√]';
update public.event_questions set question = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(question, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'), answer = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(answer, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'), asker_name = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(asker_name, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“') where question ~ '[Äü√]' or answer ~ '[Äü√]' or asker_name ~ '[Äü√]';
update public.chat_messages set body = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(body, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“') where body ~ '[Äü√]';
update public.chat_threads set title = replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(title, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“') where title ~ '[Äü√]';
update public.events set faqs = (replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(faqs::text, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'))::jsonb where faqs::text ~ '[Äü√]';
update public.event_bookings set registrant = (replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(registrant::text, 'üçé', '🍎'), 'üê¶', '🐦'), 'üôè', '🙏'), 'üçï', '🍕'), 'üëç', '👍'), 'üòä', '😊'), 'üìö', '📚'), '‚Äô', '’'), '‚Äù', '”'), '‚Äì', '–'), '‚Äú', '“'))::jsonb where registrant::text ~ '[Äü√]';

-- 8. Test purchases on (dev only): lets the app record Xcode test subscriptions for cloud backup.
insert into private.app_settings (key, value) values ('test_purchases', 'on')
on conflict (key) do update set value = 'on';

commit;
