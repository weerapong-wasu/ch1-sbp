-- ════════════════════════════════════════════════════════════════════
-- Chapter One Shine Bang Pho — remove the West façade from EXT scope
-- Run in: Supabase Dashboard → SQL Editor
--
-- Why: the West elevation is the party-wall side. It carries no paint
-- scope, does not appear in the damage survey, and is not in contract
-- PS-CH-BPO-FLOMA-002/2569. The original seed created it in error, so
-- the façade grid read 4 × 4 = 16 cells instead of the contracted
-- 3 × 4 = 12, understating EXT % completion across the board.
--
-- Only needed if the 16-cell version of db/scope_ext_seed.sql already
-- ran. On a fresh database the seed never creates these rows and this
-- script is a no-op. Safe to re-run either way.
--
-- ⚠️ This DELETES rows. Any status/pct recorded against a West cell is
-- discarded — check the preview below before running the delete.
-- ════════════════════════════════════════════════════════════════════

-- ─── 1. preview what will be deleted (run this first) ───────────────
-- select sx.zone, sx.elevation, sx.status, sx.pct
-- from public.scope_ext sx
-- join public.projects p on p.id = sx.project_id
-- where p.code = 'CH1-SBP-2026' and sx.zone = 'West'
-- order by sx.elevation;

-- ─── 2. delete ──────────────────────────────────────────────────────
delete from public.scope_ext sx
using public.projects p
where sx.project_id = p.id
  and p.code = 'CH1-SBP-2026'
  and sx.zone = 'West';

-- ─── 3. verify — expect 12 rows, 3 zones ────────────────────────────
-- select zone, count(*) as cells
-- from public.scope_ext sx
-- join public.projects p on p.id = sx.project_id
-- where p.code = 'CH1-SBP-2026'
-- group by zone order by zone;
