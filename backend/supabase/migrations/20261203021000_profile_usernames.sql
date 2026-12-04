-- Existing profiles remain eligible for setup until the owner claims a username.
alter table public.profiles
  add column username text,
  add constraint profiles_username_format check (
    username is null or username collate "C" ~ '^[a-z0-9_]{3,24}$'
  ),
  add constraint profiles_username_unique unique (username);

create function public.get_profile_username() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object('username',
    (select username from public.profiles where id = auth.uid()));
$$;

create function public.claim_profile_username(requested text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  account_id uuid := auth.uid();
  current_name text;
  candidate text;
begin
  if account_id is null then
    raise exception 'Sign-in required' using errcode = '42501';
  end if;

  -- Lock a single profile so concurrent requests and retries cannot replace a claim.
  select username into current_name from public.profiles
    where id = account_id for update;
  if not found then
    raise exception 'Profile unavailable' using errcode = '22023';
  end if;
  if current_name is not null then
    return jsonb_build_object('status', 'assigned', 'username', current_name);
  end if;

  if requested is not null then
    candidate := lower(btrim(requested) collate "C");
    if candidate collate "C" !~ '^[a-z0-9_]{3,24}$' then
      return jsonb_build_object('status', 'invalid');
    end if;
  end if;

  for attempt in 1..8 loop
    if requested is null then
      candidate := 'shogun_' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12);
    end if;

    begin
      update public.profiles set username = candidate where id = account_id;
      return jsonb_build_object('status', 'assigned', 'username', candidate);
    exception when unique_violation then
      if requested is not null then
        return jsonb_build_object('status', 'unavailable');
      end if;
    end;
  end loop;

  raise exception 'Could not generate an available username' using errcode = '40001';
end;
$$;

revoke all on function public.get_profile_username(), public.claim_profile_username(text)
  from public, anon, authenticated;
grant execute on function public.get_profile_username(), public.claim_profile_username(text)
  to authenticated;
