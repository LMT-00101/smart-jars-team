import { existsSync } from 'node:fs';

// Local development convenience: load backend/.env if present. On Render, variables come from the dashboard.
if (existsSync('.env')) {
  process.loadEnvFile('.env');
}
