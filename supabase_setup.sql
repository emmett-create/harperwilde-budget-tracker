-- Run this in Supabase → SQL Editor (in the SAME shared project as
-- madegood-budget-tracker / moonjuice-budget-tracker / tacgrowth-budget-tracker
-- / drsquatch-budget-tracker / magna-budget-tracker — same reasoning each
-- time: reuse the shared free-tier project rather than set up a new one).
--
-- Harper Wilde: $25K budget, program runs through 12/31/2026 (Aurielle's ask
-- in the team call, 2026-10-21). Brand-new tracker, built with Lumanu + the
-- DocuSign inbox already in from day one — no migration history to replay,
-- just the final schema. Single category (same convention as Dr. Squatch) —
-- no a8_paid/{client}_paid/shipping split, so every row is Lumanu-eligible
-- once it has a source ('invoice_email') or attached invoice.
--
-- UPDATE 2026-12-14 — "harperwilde" entry added to the bridge's CLIENTS dict
-- (gl_account "Harper Wilde", confirmed directly against Lumanu's live
-- Projects list) and invoice_number/invoice_date/invoice_upload_failed added
-- below — the bridge's /webhook/invoice endpoint writes these for every
-- client unconditionally (whenever Claude extracts them from the PDF, or
-- when a PDF upload fails), so a table created without them would 400 the
-- first real invoice email that comes in. Table had never actually been
-- created in Supabase until now — the repo/frontend/bridge wiring were all
-- built ahead of time, but this file was never run.

CREATE TABLE harperwilde_budget_entries (
  id                uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  date              date NOT NULL,
  category          text CHECK (category IN ('paid_influencers')),
  entry_type        text NOT NULL DEFAULT 'actual' CHECK (entry_type IN ('actual', 'planned')),
  creator_handle    text,
  description       text,
  amount            numeric(12, 2) NOT NULL,
  notes             text,
  status            text NOT NULL DEFAULT 'confirmed',        -- 'pending' = sitting in the Needs Review inbox
  source            text NOT NULL DEFAULT 'manual',            -- 'invoice_email' | 'manual' | (docusign zap, if added later)
  ready_to_invoice  boolean NOT NULL DEFAULT false,
  billing_id        text,                                      -- Lumanu ID or billing email
  due_date          date,
  po_number         text,
  invoice_number    text,
  invoice_date      date,
  invoice_upload_failed boolean NOT NULL DEFAULT false,         -- set by the bridge if a PDF upload fails; "Attach invoice" clears it
  lumanu_status     text NOT NULL DEFAULT 'not_sent'
    CHECK (lumanu_status IN ('not_sent','needs_approval','approved','pending','issued','canceled')),
  lumanu_payable_id text,                                     -- set once actually sent to Lumanu; prevents double-sends
  invoice_path      text,                                     -- path in the private "invoices" Storage bucket
  contract_link     text,                                     -- plain link to the signed contract (DocuSign or any URL)
  planned_amount    numeric(12, 2),                            -- unused (Planned was retired 2026-09-22), kept for schema parity
  created_at        timestamptz DEFAULT now()
);

-- Allow public read/write (no login required — internal tool, same as every other tracker)
ALTER TABLE harperwilde_budget_entries ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Public read"   ON harperwilde_budget_entries FOR SELECT USING (true);
CREATE POLICY "Public insert" ON harperwilde_budget_entries FOR INSERT WITH CHECK (true);
CREATE POLICY "Public update" ON harperwilde_budget_entries FOR UPDATE USING (true);
CREATE POLICY "Public delete" ON harperwilde_budget_entries FOR DELETE USING (true);

-- This shared project predates Supabase's 2026-10-30 policy change, so these
-- GRANTs shouldn't be needed — but if the Data API can't reach the table,
-- run these too (see moonjuice-budget-tracker/supabase_setup.sql):
--   grant select on public.harperwilde_budget_entries to anon;
--   grant select, insert, update, delete on public.harperwilde_budget_entries to authenticated;
--   grant select, insert, update, delete on public.harperwilde_budget_entries to service_role;

-- Reuses the existing "invoices" Storage bucket already created for
-- MadeGood/Moon Juice/TAC Growth/Dr. Squatch — paths are namespaced by
-- client, so no collision. Nothing to create here.
