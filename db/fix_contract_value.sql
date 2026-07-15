-- ════════════════════════════════════════════════════════════════════
-- Chapter One Shine Bang Pho — correct the stale ฿6,500,000 contract value
-- Run in: Supabase Dashboard → SQL Editor
--
-- WHY THIS FILE EXISTS: the seeds in db/schema.sql, db/payment_milestones.sql
-- and db/evm_baseline.sql are all ON CONFLICT DO NOTHING. Fixing the numbers
-- in those files only helps a FRESH database — it does not touch rows that
-- already exist. This script updates the rows in place.
--
-- ฿6,500,000 is a stale figure inherited from the Chapter One Modern Dutch
-- base. The real combined value of the two signed contracts is:
--   PS-CH-BPO-FLOMA-001/2569  interior   1,345,450.64
--   PS-CH-BPO-FLOMA-002/2569  exterior     260,652.00
--                                        ──────────────
--                              combined   1,606,102.64
--
-- This corrects VALUES ONLY. No billing logic, no thresholds, no statuses.
-- Safe to re-run (every statement is idempotent / guarded).
-- ════════════════════════════════════════════════════════════════════


-- ─── 0. PREVIEW — run this first, before any update ─────────────────
-- select 'projects' as tbl, contract_value::text as value from public.projects
--   where code = 'CH1-SBP-2026'
-- union all
-- select 'evm_baseline ' || revision, bac_thb::text from public.evm_baseline b
--   join public.projects p on p.id = b.project_id where p.code = 'CH1-SBP-2026'
-- union all
-- select 'milestone ' || m.milestone_no || ' (' || m.status || ')', m.amount::text
--   from public.payment_milestones m
--   join public.projects p on p.id = m.project_id where p.code = 'CH1-SBP-2026'
--   order by 1;


-- ─── 1. projects.contract_value ─────────────────────────────────────
update public.projects
   set contract_value = 1606102.64
 where code = 'CH1-SBP-2026'
   and contract_value is distinct from 1606102.64;


-- ─── 2. evm_baseline.bac_thb ────────────────────────────────────────
-- The EVM denominator. While this reads 6,500,000 every CPI / SPI / EAC
-- the dashboard shows is computed against a contract ~4x too large.
-- The audit trigger on evm_baseline records this change automatically.
update public.evm_baseline b
   set bac_thb = 1606102.64
  from public.projects p
 where p.id = b.project_id
   and p.code = 'CH1-SBP-2026'
   and b.bac_thb is distinct from 1606102.64;


-- ─── 3. payment_milestones.amount ───────────────────────────────────
-- Rescaled from 6,500,000 to 1,606,102.64. The 20/30/30/20 split is
-- UNCHANGED — only the base value moves. Reconciles to the cent:
--   321,220.53 + 481,830.79 + 481,830.79 + 321,220.53 = 1,606,102.64
--
-- ⚠️ GUARDED: only rows still 'pending' are touched. Retroactively
--    restating the amount of an already-invoiced or already-paid
--    installment is an accounting decision, not a data fix — this
--    script will not make it for you. Step 4 reports any such rows.
update public.payment_milestones m
   set amount = v.amount
  from public.projects p,
       (values (1, 321220.53::numeric),
               (2, 481830.79::numeric),
               (3, 481830.79::numeric),
               (4, 321220.53::numeric)
       ) as v(milestone_no, amount)
 where p.id = m.project_id
   and p.code = 'CH1-SBP-2026'
   and m.milestone_no = v.milestone_no
   and m.status = 'pending'
   and m.amount is distinct from v.amount;


-- ─── 4. any milestone NOT corrected (invoiced/paid) — needs a human ──
-- Expect ZERO rows. If this returns anything, an installment was already
-- billed at the old 6.5M-based amount: STOP and resolve it as an
-- accounting matter before going further.
select m.milestone_no, m.milestone_name, m.status, m.amount, m.paid_date
  from public.payment_milestones m
  join public.projects p on p.id = m.project_id
 where p.code = 'CH1-SBP-2026'
   and m.status <> 'pending';


-- ─── 5. VERIFY ──────────────────────────────────────────────────────
-- Expect: contract_value 1606102.64 · bac_thb 1606102.64 ·
--         milestones_sum 1606102.64 · variance 0.00
--
-- select p.contract_value,
--        (select bac_thb from public.evm_baseline b
--          where b.project_id = p.id order by locked_at desc limit 1) as bac_thb,
--        (select sum(amount) from public.payment_milestones m
--          where m.project_id = p.id)                                 as milestones_sum,
--        p.contract_value - (select sum(amount) from public.payment_milestones m
--          where m.project_id = p.id)                                 as variance
--   from public.projects p
--  where p.code = 'CH1-SBP-2026';
