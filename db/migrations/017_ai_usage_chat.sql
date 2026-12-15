-- The guests' chat assistant (mobile app) writes its calls to the AI ledger.
-- One transaction, safe to re-run. No words of a conversation are stored.
ALTER TABLE ai_usage DROP CONSTRAINT IF EXISTS ai_usage_feature_check;
ALTER TABLE ai_usage ADD CONSTRAINT ai_usage_feature_check
  CHECK (feature IN ('translate', 'assist', 'seo', 'alt', 'chat', 'check'));
