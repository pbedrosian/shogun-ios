-- A saved viewing supplies the first personal rating without replacing an established one.
-- Owned copies and viewing history remain independent records.
create function private.seed_personal_rating_from_viewing() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  if new.rating is null then return new; end if;
  if tg_op = 'UPDATE' then
    if new.rating is not distinct from old.rating then return new; end if;
  end if;

  insert into public.personal_movie_state(user_id, movie_id, watched, rating)
    values (new.user_id, new.movie_id, true, new.rating)
    on conflict (user_id, movie_id) do update set rating = excluded.rating
    where personal_movie_state.rating is null;
  return new;
end
$$;

create trigger seed_personal_rating_from_viewing
  after insert or update of rating on public.movie_viewings
  for each row execute function private.seed_personal_rating_from_viewing();

revoke all on function private.seed_personal_rating_from_viewing() from public, anon, authenticated;
