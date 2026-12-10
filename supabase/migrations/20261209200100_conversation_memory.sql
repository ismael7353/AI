create extension if not exists pg_cron with schema pg_catalog;

create table if not exists public.conversation_messages (
    id bigint generated always as identity primary key,
    user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
    event_id text not null,
    source_package text not null check (char_length(source_package) <= 255),
    conversation_id text not null check (char_length(conversation_id) <= 512),
    contact text not null check (char_length(contact) <= 255),
    direction text not null check (direction in ('incoming', 'outgoing')),
    body text not null check (char_length(body) between 1 and 4000),
    message_at timestamptz not null,
    created_at timestamptz not null default now(),
    unique (user_id, event_id)
);

create index if not exists conversation_messages_lookup_idx
    on public.conversation_messages (user_id, source_package, conversation_id, created_at desc);

create index if not exists conversation_messages_expiry_idx
    on public.conversation_messages (created_at);

alter table public.conversation_messages enable row level security;

drop policy if exists "Users read their own conversation messages"
    on public.conversation_messages;
create policy "Users read their own conversation messages"
    on public.conversation_messages
    for select
    to authenticated
    using ((select auth.uid()) = user_id);

drop policy if exists "Users insert their own conversation messages"
    on public.conversation_messages;
create policy "Users insert their own conversation messages"
    on public.conversation_messages
    for insert
    to authenticated
    with check ((select auth.uid()) = user_id);

revoke all on public.conversation_messages from anon, authenticated, public;
grant select on public.conversation_messages to authenticated;
grant insert (
    event_id,
    source_package,
    conversation_id,
    contact,
    direction,
    body,
    message_at
) on public.conversation_messages to authenticated;
grant usage, select on sequence public.conversation_messages_id_seq to authenticated;
grant usage on schema public to authenticated;

select cron.schedule(
    'flowphone-delete-expired-conversation-messages',
    '17 3 * * *',
    $job$
        delete from public.conversation_messages
        where created_at < now() - interval '30 days';
    $job$
)
where not exists (
    select 1
    from cron.job
    where jobname = 'flowphone-delete-expired-conversation-messages'
);
