import { readFileSync } from 'node:fs';
import { getRemoteConfig } from 'firebase-admin/remote-config';
import { getApps } from 'firebase-admin/app';
import type { MirroredConfig } from './limits.js';
export const DEFAULTS_PATH = new URL('../../../app/assets/config/config_default.json', import.meta.url);
function pick(credits: Record<string, unknown>, limits: Record<string, unknown>): MirroredConfig {
  return {
    maxReservationMicro: credits.maxReservationMicro as number,
    overrunCapPct: credits.overrunCapPct as number,
    dailyRequestsPerUser: limits.dailyRequestsPerUser as number,
  };
}
/** The values bundled with the app (what a client uses before it fetches). */
export function fromDefaults(): MirroredConfig {
  const json = JSON.parse(readFileSync(DEFAULTS_PATH, 'utf8')) as Record<string, Record<string, unknown>>;
  return pick(json.cfg_credits, json.cfg_limits);
}
/** The values in the project's published Remote_Config template; falls back to the bundled defaults per section. */
export async function fromTemplate(appName: string): Promise<MirroredConfig> {
  const app = getApps().find((a) => a.name === appName);
  if (!app) throw new Error('Firebase app is not initialised');
  const template = await getRemoteConfig(app).getTemplate();
  const read = (name: string) => {
    const value = template.parameters[name]?.defaultValue as { value?: string } | undefined;
    return value?.value ? (JSON.parse(value.value) as Record<string, unknown>) : undefined;
  };
  const defaults = JSON.parse(readFileSync(DEFAULTS_PATH, 'utf8')) as Record<string, Record<string, unknown>>;
  return pick(read('cfg_credits') ?? defaults.cfg_credits, read('cfg_limits') ?? defaults.cfg_limits);
}
