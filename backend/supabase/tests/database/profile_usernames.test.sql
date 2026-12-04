begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select no_plan();

insert into auth.users (id, email) values
  ('10000000-0000-0000-0000-000000000093', 'username-one@shogun.test'),
  ('10000000-0000-0000-0000-000000000094', 'username-two@shogun.test');
insert into public.profiles (id) values
  ('10000000-0000-0000-0000-000000000093'),
  ('10000000-0000-0000-0000-000000000094') on conflict do nothing;

select ok(not has_function_privilege('anon', 'public.get_profile_username()', 'execute'),
  'anonymous users cannot read username setup state');
select ok(not has_function_privilege('anon', 'public.claim_profile_username(text)', 'execute'),
  'anonymous users cannot claim usernames');
select ok(not has_column_privilege('authenticated', 'public.profiles', 'username', 'UPDATE'),
  'clients cannot overwrite usernames directly');
select throws_ok($$select claim_profile_username('shogun')$$, '42501', null,
  'a claim requires an authenticated account ID');

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-000000000093', true);
select is(get_profile_username(), '{"username":null}'::jsonb,
  'existing accounts start without usernames');
select is(claim_profile_username('a!')->>'status', 'invalid', 'rejects invalid input');
select is(claim_profile_username('ſhogun')->>'status', 'invalid', 'rejects non-ASCII letters');
select is(claim_profile_username('  Film_Fan  ')->>'username', 'film_fan',
  'chosen username is normalized and assigned');
select is(claim_profile_username('other_name')->>'username', 'film_fan',
  'a retry cannot overwrite the first claim');

select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-000000000094', true);
select is(get_profile_username(), '{"username":null}'::jsonb,
  'the setup read returns only the caller’s profile');
select is(claim_profile_username('FILM_FAN')->>'status', 'unavailable',
  'case differences cannot bypass uniqueness');
select matches(claim_profile_username(null)->>'username', '^shogun_[a-f0-9]{12}$',
  'generated usernames are valid and reserved');
select is(claim_profile_username(null)->>'username', get_profile_username()->>'username',
  'retrying a generated claim returns the same username');

reset role;
select throws_ok(
  $$update public.profiles set username = 'film_fan'
       where id = '10000000-0000-0000-0000-000000000094'$$,
  '23505', null, 'database constraint rejects duplicate claims');
select * from finish();
rollback;
