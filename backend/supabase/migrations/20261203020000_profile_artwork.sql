-- Account-private, bounded JPEGs. Account removal cascades through profiles.
create table private.profile_artwork (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  photo bytea check (photo is null or (
    octet_length(photo) between 4 and 98304 and substring(photo for 3) = decode('ffd8ff', 'hex')
  )),
  banner bytea check (banner is null or (
    octet_length(banner) between 4 and 163840 and substring(banner for 3) = decode('ffd8ff', 'hex')
  ))
);
alter table private.profile_artwork enable row level security;
revoke all on private.profile_artwork from public, anon, authenticated;

create function public.get_profile_artwork() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(
    (select jsonb_build_object('photo', replace(encode(photo, 'base64'), chr(10), ''), 'banner', replace(encode(banner, 'base64'), chr(10), ''))
     from private.profile_artwork where user_id = auth.uid()),
    '{}'::jsonb
  );
$$;

-- An omitted field preserves the current value, even if another device changed it.
create function public.save_profile_artwork(changes jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  account_id uuid := auth.uid();
  new_photo bytea;
  new_banner bytea;
begin
  if account_id is null then
    raise exception 'Sign-in required' using errcode = '42501';
  end if;
  if changes is null or jsonb_typeof(changes) <> 'object'
      or (changes - 'photo' - 'banner') <> '{}'::jsonb
      or (changes ? 'photo' and jsonb_typeof(changes->'photo') not in ('string', 'null'))
      or (changes ? 'banner' and jsonb_typeof(changes->'banner') not in ('string', 'null'))
      or length(coalesce(changes->>'photo', '')) > 131072
      or length(coalesce(changes->>'banner', '')) > 218456 then
    raise exception 'Invalid profile artwork' using errcode = '22023';
  end if;
  if changes = '{}'::jsonb then
    return public.get_profile_artwork();
  end if;

  new_photo := decode(changes->>'photo', 'base64');
  new_banner := decode(changes->>'banner', 'base64');
  insert into private.profile_artwork as artwork(user_id, photo, banner)
    values(account_id, new_photo, new_banner)
    on conflict (user_id) do update set
      photo = case when changes ? 'photo' then excluded.photo else artwork.photo end,
      banner = case when changes ? 'banner' then excluded.banner else artwork.banner end
    returning photo, banner into new_photo, new_banner;

  return jsonb_build_object(
    'photo', replace(encode(new_photo, 'base64'), chr(10), ''), 'banner', replace(encode(new_banner, 'base64'), chr(10), ''));
end;
$$;

revoke all on function public.get_profile_artwork(), public.save_profile_artwork(jsonb)
  from public, anon, authenticated;
grant execute on function public.get_profile_artwork(), public.save_profile_artwork(jsonb)
  to authenticated;
