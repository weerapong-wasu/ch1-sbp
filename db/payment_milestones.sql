-- ════════════════════════════════════════════════════════════════════
-- Chapter One Shine Bang Pho — Payment Milestones (table + seed + RLS)
-- Run in: Supabase Dashboard → SQL Editor (after db/schema.sql)
-- Effect:  creates public.payment_milestones, seeds 4 CH1-SBP
--          installments, applies RLS (client = read-only,
--          admin / internal = full read/write).
-- Safe to re-run: table uses IF NOT EXISTS, seed uses ON CONFLICT,
--                 every policy is dropped first.
-- ════════════════════════════════════════════════════════════════════

-- ─── table ──────────────────────────────────────────────────────────
create table if not exists public.payment_milestones (
  id              uuid          primary key default gen_random_uuid(),
  project_id      uuid          not null references public.projects(id) on delete cascade,
  milestone_no    int           not null,
  milestone_name  text          not null,
  threshold_pct   numeric(5,2)  not null,
  amount          numeric(14,2),
  status          text          not null default 'pending'
                                check (status in ('pending','invoiced','paid')),
  paid_date       date,
  created_at      timestamptz   not null default now(),
  unique (project_id, milestone_no)
);

create index if not exists idx_payment_milestones_project
  on public.payment_milestones (project_id, milestone_no);

-- ─── seed: CH1-SBP 4 installments ───────────────────────────────────
-- Total contract value: 1,606,102.64 THB — the COMBINED value of both
-- signed contracts (001 interior 1,345,450.64 + 002 exterior 260,652.00).
--
-- Amounts below were rescaled from a stale 6,500,000.00. The split is
-- unchanged (20/30/30/20, exactly as before) and the four amounts still
-- reconcile to the contract value to the cent:
--   321,220.53 + 481,830.79 + 481,830.79 + 321,220.53 = 1,606,102.64 ✓
-- Thresholds and billing logic are untouched.
--
-- ⚠️ This table BLENDS the two contracts into one payment schedule
--    driven by a single overall %. That is the defect Stage 3 replaces
--    (see db/contracts.sql — per-contract, trigger-driven). This seed is
--    an interim correction so the live numbers are not wrong; it is not
--    the target model. Thresholds/amounts here are still a default, NOT
--    read off the signed payment schedule — confirm before relying on them.
insert into public.payment_milestones
  (project_id, milestone_no, milestone_name, threshold_pct, amount, status)
select p.id, v.milestone_no, v.milestone_name, v.threshold_pct, v.amount, 'pending'
from public.projects p
cross join (values
  (1, 'ลงนามสัญญา / เงินล่วงหน้า',   0.00,   321220.53),
  (2, 'ดำเนินงานเสร็จ 40%',          40.00,   481830.79),
  (3, 'ดำเนินงานเสร็จ 75%',          75.00,   481830.79),
  (4, 'เสร็จ 100% + ส่งมอบ',        100.00,   321220.53)
) as v(milestone_no, milestone_name, threshold_pct, amount)
where p.code = 'CH1-SBP-2026'
on conflict (project_id, milestone_no) do nothing;

-- ─── RLS ────────────────────────────────────────────────────────────
alter table public.payment_milestones enable row level security;

drop policy if exists "pm_read_authed"      on public.payment_milestones;
drop policy if exists "pm_write_internal"   on public.payment_milestones;
drop policy if exists "pm_update_internal"  on public.payment_milestones;
drop policy if exists "pm_delete_internal"  on public.payment_milestones;

create policy "pm_read_authed"
  on public.payment_milestones for select
  to authenticated
  using (true);

create policy "pm_write_internal"
  on public.payment_milestones for insert
  to authenticated
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid()
        and p.role in ('admin','internal')
    )
  );

create policy "pm_update_internal"
  on public.payment_milestones for update
  to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid()
        and p.role in ('admin','internal')
    )
  );

create policy "pm_delete_internal"
  on public.payment_milestones for delete
  to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid()
        and p.role in ('admin','internal')
    )
  );

-- ─── verify ─────────────────────────────────────────────────────────
-- select milestone_no, milestone_name, threshold_pct, amount, status
-- from public.payment_milestones
-- order by milestone_no;
--
-- select schemaname, tablename, policyname, cmd, roles
-- from pg_policies
-- where tablename = 'payment_milestones'
-- order by policyname;
