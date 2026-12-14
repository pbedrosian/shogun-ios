begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select no_plan();

insert into auth.users(id,email) values
  ('10000000-0000-0000-0000-000000000095','viewing-a@shogun.test'),
  ('10000000-0000-0000-0000-000000000096','viewing-b@shogun.test');
insert into public.profiles(id) values
  ('10000000-0000-0000-0000-000000000095'),
  ('10000000-0000-0000-0000-000000000096') on conflict do nothing;
insert into public.movies(id,source,created_by,title) values
  ('30000000-0000-0000-0000-000000000095','manual','10000000-0000-0000-0000-000000000095','Manual film');

select ok(not has_function_privilege('anon','public.movie_viewing_timeline()','execute'),
 'anonymous users cannot read a timeline');
select ok(not has_function_privilege('authenticated','public.import_movie_viewing(uuid,uuid,bigint,jsonb,date,smallint)','execute'),
 'clients cannot claim an actor or submit provider metadata');
select ok(not has_table_privilege('authenticated','public.movie_viewings','INSERT'),
 'clients cannot bypass viewing validation');

select lives_ok($$select import_movie_viewing('10000000-0000-0000-0000-000000000095',
  '40000000-0000-0000-0000-000000000095', 2147483000,
  '{"title":"Unowned film","year":2000,"genres":[]}', '2024-02-01', 4::smallint)$$,
  'the provider path logs an unowned film');
select is((select count(*) from public.owned_copies c join public.movies m on m.id=c.movie_id
  where m.tmdb_id=2147483000), 0::bigint, 'logging creates no owned copies');

set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000095',true);
select is(movie_viewing_timeline()->0->'movie'->>'title','Unowned film','the owner can read unowned metadata');
select lives_ok($$select log_movie_viewing('40000000-0000-0000-0000-000000000096',
  (select id from movies where tmdb_id=2147483000), '2024-02-02', null)$$,'a rewatch has its own entry');
select lives_ok($$select log_movie_viewing('40000000-0000-0000-0000-000000000096',
  (select id from movies where tmdb_id=2147483000), '2024-02-02', null)$$,'a network retry is idempotent');
select is(jsonb_array_length(movie_viewing_timeline()),2,'two distinct viewings persist');
select is(movie_viewing_timeline()->0->>'viewed_on','2024-02-02','latest viewing date comes first');
select is(movie_viewing_timeline()->0->>'rating',null,'an optional rating can be omitted');
select is(movie_viewing_timeline()->1->>'rating','4','a rating belongs to its viewing');
select is((select rating::text from personal_movie_state where movie_id =
  (select id from movies where tmdb_id=2147483000)), '4', 'the first rated viewing seeds the personal rating');

-- Use the same provider result to add an owned copy after logging the unowned film.
reset role;
select is(import_catalog_movie('10000000-0000-0000-0000-000000000095',
  '50000000-0000-0000-0000-000000000095',
  (select default_library_id from user_preferences where user_id='10000000-0000-0000-0000-000000000095'),
  '{"title":"Unowned film","year":2000,"genres":[]}', '["Blu-ray"]', 2147483000),
  (select id from movies where tmdb_id=2147483000), 'adding a copy uses the same film ID');
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000095',true);
select is((select s->>'rating' from jsonb_array_elements(collection_snapshot()->'states') s
  where s->>'movie_id' = (select id::text from movies where tmdb_id=2147483000)),
  '4', 'refresh after adding an owned copy preserves the personal rating');
select is(movie_viewing_timeline()->1->>'rating', '4', 'refresh preserves the original viewing stars');
select throws_ok($$select log_movie_viewing('40000000-0000-0000-0000-000000000096',
  (select id from movies where tmdb_id=2147483000), '2024-02-03', null)$$,
  '22023',null,'a retry cannot change the original intent');

select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000096',true);
select is(movie_viewing_timeline(),'[]'::jsonb,'another user sees no timeline entries');
select is((select count(*) from movie_viewings),0::bigint,'RLS protects direct reads too');
select throws_ok($$select correct_movie_viewing('40000000-0000-0000-0000-000000000095',
  '2024-02-04', 5::smallint)$$,'42501',null,'another user cannot edit an entry');
select lives_ok($$select remove_movie_viewing('40000000-0000-0000-0000-000000000095')$$,
  'deletion is idempotent and discloses no other account data');
select throws_ok($$select log_movie_viewing('40000000-0000-0000-0000-000000000097',
  '30000000-0000-0000-0000-000000000095','2024-02-02',null)$$,
  '42501',null,'private manual movies cannot be logged by outsiders');
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000095',true);
select lives_ok($$select correct_movie_viewing('40000000-0000-0000-0000-000000000095',
  '2024-02-04', 5::smallint)$$,'the owner can correct the date and rating');
select is(movie_viewing_timeline()->0->>'rating','5','the corrected entry moves to the newer date');
select is((select rating::text from personal_movie_state where movie_id =
  (select id from movies where tmdb_id=2147483000)), '4', 'editing viewing stars preserves an existing personal rating');
select is(save_movie_diary((select id from movies where tmdb_id=2147483000), true, 3::smallint),
  true, 'the personal rating can be changed explicitly after adding the film');
select is(movie_viewing_timeline()->0->>'rating', '5', 'changing the personal rating preserves viewing history');
select lives_ok($$select remove_movie_viewing('40000000-0000-0000-0000-000000000095')$$,
  'an owner can delete an accidental viewing');
select is(jsonb_array_length(movie_viewing_timeline()),1,'deleting one viewing preserves the rewatch');
reset role;

select * from finish();
rollback;
