import { execFileSync } from 'node:child_process';

/** Rebuilds the integration database once per run, with the 12 restaurants of the design as its fixture (016 has its own test). Without TEST_DATABASE_URL the integration tests skip. */
export default function setup() {
  const url = process.env.TEST_DATABASE_URL;
  if (!url) return;
  execFileSync(process.execPath, ['scripts/reset-db.mjs', '--without-outlets'], {
    stdio: 'inherit',
    env: { ...process.env, RESET_DATABASE_URL: url },
  });
}
