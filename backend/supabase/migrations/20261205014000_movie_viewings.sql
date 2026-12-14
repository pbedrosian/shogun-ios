create table public.movie_viewings (
  user_id uuid not null references public.profiles(id) on delete cascade,
  id uuid not null,
  movie_id uuid not null references public.movies(id),
  viewed_on date not null check (viewed_on >= date '1870-01-01'),
  rating smallint check (rating between 1 and 5),
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);
create index movie_viewings_timeline on public.movie_viewings(user_id, viewed_on desc, created_at desc, id desc);
alter table public.movie_viewings enable row level security;
revoke all on public.movie_viewings from anon, authenticated;
grant select on public.movie_viewings to authenticated;
grant all on public.movie_viewings to service_role;
create policy movie_viewings_read on public.movie_viewings for select to authenticated
  using (user_id = (select auth.uid()));

create function private.record_movie_viewing(
  actor uuid, viewing_id uuid, target_movie uuid, day date, stars smallint
) returns void language plpgsql security definer set search_path = '' as $$
begin
  if actor is null then raise exception 'Account required' using errcode = '42501'; end if;
  -- Allow the next UTC day for clients east of UTC. The date picker caps at local today.
  if day is null or day < date '1870-01-01' or day > (now() at time zone 'UTC')::date + 1
    or (stars is not null and stars not between 1 and 5) then
    raise exception 'Invalid viewing date or rating' using errcode = '22023';
  end if;
  insert into public.movie_viewings(user_id, id, movie_id, viewed_on, rating)
    values (actor, viewing_id, target_movie, day, stars)
    on conflict (user_id, id) do nothing;
  if not exists (
    select 1 from public.movie_viewings v where v.user_id = actor and v.id = viewing_id
      and v.movie_id = target_movie and v.viewed_on = day and v.rating is not distinct from stars
  ) then
    raise exception 'Viewing request already used' using errcode = '22023';
  end if;
  insert into public.personal_movie_state(user_id, movie_id, watched) values (actor, target_movie, true)
    on conflict (user_id, movie_id) do update set watched = true
    where not personal_movie_state.watched;
end
$$;
revoke all on function private.record_movie_viewing(uuid,uuid,uuid,date,smallint) from public, anon, authenticated;

create function public.log_movie_viewing(viewing_id uuid, target_movie uuid, day date, stars smallint)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not private.can_read_movie(target_movie) then
    raise exception 'Movie is unavailable' using errcode = '42501';
  end if;
  perform private.record_movie_viewing(auth.uid(), viewing_id, target_movie, day, stars);
end
$$;
revoke all on function public.log_movie_viewing(uuid,uuid,date,smallint) from public, anon, authenticated;
grant execute on function public.log_movie_viewing(uuid,uuid,date,smallint) to authenticated;

-- Provider identity and metadata are verified by the authenticated catalog function.
create function public.import_movie_viewing(
  actor uuid, viewing_id uuid, provider_id bigint, metadata jsonb, day date, stars smallint
) returns void language plpgsql security definer set search_path = '' as $$
declare film uuid;
begin
  if actor is null or provider_id is null or provider_id not between 1 and 2147483647 then
    raise exception 'Invalid catalog viewing' using errcode = '22023';
  end if;
  -- Serialize with library imports so both paths resolve to the same movie.
  perform pg_advisory_xact_lock(hashtextextended('tmdb:' || provider_id::text, 3));
  select id into film from public.movies where tmdb_id = provider_id;
  if film is null then
    insert into public.movies(source, tmdb_id, created_by, title, release_year, synopsis,
      director, runtime_minutes, genres, poster_path)
    values ('tmdb', provider_id, actor, btrim(metadata->>'title'), (metadata->>'year')::integer,
      coalesce(metadata->>'synopsis',''), nullif(btrim(metadata->>'director'),''),
      (metadata->>'runtimeMinutes')::integer,
      array(select jsonb_array_elements_text(coalesce(metadata->'genres','[]'))),
      nullif(metadata->>'posterURL',''))
    returning id into film;
  end if;
  perform private.record_movie_viewing(actor, viewing_id, film, day, stars);
end
$$;
revoke all on function public.import_movie_viewing(uuid,uuid,bigint,jsonb,date,smallint) from public, anon, authenticated;
grant execute on function public.import_movie_viewing(uuid,uuid,bigint,jsonb,date,smallint) to service_role;

create function public.movie_viewing_timeline() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', v.id, 'viewed_on', v.viewed_on, 'rating', v.rating,
    'movie', to_jsonb(m) || jsonb_build_object('cover_poster_path',
      case when c.poster_path is not null then 'https://image.tmdb.org/t/p/w342' || c.poster_path end)
  ) order by v.viewed_on desc, v.created_at desc, v.id desc), '[]'::jsonb)
  from public.movie_viewings v join public.movies m on m.id = v.movie_id
  left join public.movie_cover_preferences c on c.movie_id = m.id and c.user_id = auth.uid()
  where v.user_id = auth.uid()
$$;
revoke all on function public.movie_viewing_timeline() from public, anon, authenticated;
grant execute on function public.movie_viewing_timeline() to authenticated;
