-- =============================================================================
-- SayPass — Supabase Postgres Schema & Row-Level Security (v1 Live Sync Ready)
-- =============================================================================
-- Enable Anonymous Sign-Ins in Supabase Auth -> Providers before connecting.
-- Privacy guardrail: Never store blocked app names or raw Screen Time tokens.
-- Only opt-in display names, language code, daily status, streaks, and optional
-- 24-hour voice clips live in Supabase.

create extension if not exists "pgcrypto";

create table if not exists public.circles (
    id uuid primary key default gen_random_uuid(),
    name text not null check (char_length(trim(name)) between 1 and 40),
    invite_code text not null unique check (invite_code ~ '^[A-Z0-9]{6}$'),
    created_by uuid not null references auth.users(id) on delete cascade,
    created_at timestamptz not null default now()
);

create table if not exists public.circle_members (
    circle_id uuid not null references public.circles(id) on delete cascade,
    user_id uuid not null references auth.users(id) on delete cascade,
    display_name text not null check (char_length(trim(display_name)) between 1 and 32),
    target_language text not null check (target_language in ('spanish', 'french', 'japanese', 'korean', 'german')),
    joined_at timestamptz not null default now(),
    primary key (circle_id, user_id)
);

create table if not exists public.daily_checkins (
    id uuid primary key default gen_random_uuid(),
    circle_id uuid not null references public.circles(id) on delete cascade,
    user_id uuid not null references auth.users(id) on delete cascade,
    date_iso text not null check (date_iso ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'),
    status text not null check (status in ('locked', 'unlocked', 'bypassed')),
    streak_count integer not null default 0 check (streak_count >= 0),
    duration_seconds integer not null default 0 check (duration_seconds >= 0),
    prompt_title text,
    transcript_snippet text,
    clip_storage_path text,
    updated_at timestamptz not null default now(),
    unique (circle_id, user_id, date_iso)
);

create table if not exists public.circle_interactions (
    id uuid primary key default gen_random_uuid(),
    circle_id uuid not null references public.circles(id) on delete cascade,
    from_user_id uuid not null references auth.users(id) on delete cascade,
    to_user_id uuid not null references auth.users(id) on delete cascade,
    date_iso text not null,
    kind text not null check (kind in ('nudge', 'kudos')),
    created_at timestamptz not null default now(),
    unique (circle_id, from_user_id, to_user_id, date_iso, kind)
);

-- Enable Row-Level Security on every table
alter table public.circles enable row level security;
alter table public.circle_members enable row level security;
alter table public.daily_checkins enable row level security;
alter table public.circle_interactions enable row level security;

-- Helper membership check
create or replace function public.is_circle_member(target_circle_id uuid)
returns boolean
language sql
security definer
stable
as $$
    select exists (
        select 1
        from public.circle_members
        where circle_id = target_circle_id
          and user_id = auth.uid()
    );
$$;

-- RLS Policies
create policy "Members can read joined circles"
    on public.circles for select
    using (public.is_circle_member(id));

create policy "Authenticated users can create circles"
    on public.circles for insert
    with check (auth.uid() = created_by);

create policy "Members can view fellow circle members"
    on public.circle_members for select
    using (public.is_circle_member(circle_id));

create policy "Users can manage own membership"
    on public.circle_members for insert
    with check (auth.uid() = user_id);

create policy "Users can leave circles"
    on public.circle_members for delete
    using (auth.uid() = user_id);

create policy "Members can read circle check-ins"
    on public.daily_checkins for select
    using (public.is_circle_member(circle_id));

create policy "Users can upsert own check-ins"
    on public.daily_checkins for insert
    with check (auth.uid() = user_id and public.is_circle_member(circle_id));

create policy "Users can update own check-ins"
    on public.daily_checkins for update
    using (auth.uid() = user_id);

create policy "Members can view circle interactions"
    on public.circle_interactions for select
    using (public.is_circle_member(circle_id));

create policy "Members can send nudges and kudos"
    on public.circle_interactions for insert
    with check (auth.uid() = from_user_id and public.is_circle_member(circle_id));

-- Atomic Join RPC by 6-character code
create or replace function public.join_circle_by_code(
    p_invite_code text,
    p_display_name text,
    p_language text
)
returns uuid
language plpgsql
security definer
as $$
declare
    v_circle_id uuid;
begin
    select id into v_circle_id
    from public.circles
    where invite_code = upper(trim(p_invite_code));

    if v_circle_id is null then
        raise exception 'Circle not found for code %', p_invite_code;
    end if;

    insert into public.circle_members (circle_id, user_id, display_name, target_language)
    values (v_circle_id, auth.uid(), trim(p_display_name), p_language)
    on conflict (circle_id, user_id) do update
        set display_name = excluded.display_name,
            target_language = excluded.target_language;

    return v_circle_id;
end;
$$;
