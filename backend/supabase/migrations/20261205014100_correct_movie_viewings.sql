create function public.correct_movie_viewing(viewing_id uuid, day date, stars smallint)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Account required' using errcode = '42501'; end if;
  if day is null or day > (now() at time zone 'UTC')::date + 1 then
    raise exception 'Invalid viewing date' using errcode = '22023';
  end if;
  update public.movie_viewings set viewed_on = day, rating = stars
    where user_id = auth.uid() and id = viewing_id;
  if not found then raise exception 'Viewing is unavailable' using errcode = '42501'; end if;
end
$$;
revoke all on function public.correct_movie_viewing(uuid,date,smallint) from public, anon, authenticated;
grant execute on function public.correct_movie_viewing(uuid,date,smallint) to authenticated;

create function public.remove_movie_viewing(viewing_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Account required' using errcode = '42501'; end if;
  delete from public.movie_viewings where user_id = auth.uid() and id = viewing_id;
end
$$;
revoke all on function public.remove_movie_viewing(uuid) from public, anon, authenticated;
grant execute on function public.remove_movie_viewing(uuid) to authenticated;
