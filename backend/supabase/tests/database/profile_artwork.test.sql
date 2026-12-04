begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select no_plan();

insert into auth.users(id, email) values
  ('10000000-0000-0000-0000-000000000091', 'artwork-owner@shogun.test'),
  ('10000000-0000-0000-0000-000000000092', 'artwork-other@shogun.test');
insert into public.profiles(id) values
  ('10000000-0000-0000-0000-000000000091'),
  ('10000000-0000-0000-0000-000000000092')
  on conflict do nothing;

select ok(not has_function_privilege('anon', 'public.get_profile_artwork()', 'execute'),
  'anonymous callers cannot read images');
select ok(not has_function_privilege('anon', 'public.save_profile_artwork(jsonb)', 'execute'),
  'anonymous callers cannot save images');
select ok(not has_table_privilege('authenticated', 'private.profile_artwork', 'SELECT'),
  'authenticated callers cannot access the private table directly');

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-000000000091', true);
select is(get_profile_artwork(), '{}'::jsonb, 'existing accounts start with default artwork');
select is(save_profile_artwork('{"photo":"/9j/AA==","banner":"/9j/AQ=="}'),
  '{"photo":"/9j/AA==","banner":"/9j/AQ=="}'::jsonb, 'both slots can be saved atomically');
select is(save_profile_artwork('{"photo":null}'),
  '{"photo":null,"banner":"/9j/AQ=="}'::jsonb, 'removing a photo preserves the banner');
select is(save_profile_artwork('{"photo":"/9j/Ag=="}')->>'photo',
  '/9j/Ag==', 'a photo can be replaced');
select throws_ok($$select save_profile_artwork('{"photo":"cG5n","banner":null}')$$,
  '23514', null, 'invalid photo rejects the entire edit');
select is(get_profile_artwork()->>'banner', '/9j/AQ==', 'failed edit preserves other slot');
select throws_ok($$select save_profile_artwork('{"user_id":"other"}')$$,
  '22023', null, 'cannot supply another account ID');
select throws_ok($$select save_profile_artwork(jsonb_build_object('photo', repeat('a', 131073)))$$,
  '22023', null, 'oversized images are rejected before decoding');

select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-000000000092', true);
select is(get_profile_artwork(), '{}'::jsonb, 'another account cannot see the first account artwork');

reset role;
delete from auth.users where id = '10000000-0000-0000-0000-000000000091';
select is((select count(*) from private.profile_artwork
  where user_id = '10000000-0000-0000-0000-000000000091'), 0::bigint,
  'account deletion cascades to artwork');
select * from finish();
rollback;
