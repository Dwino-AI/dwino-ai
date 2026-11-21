import { applicationDefault, getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
export const FLAVORS = {
  dev: 'dwino-ai-dev',
  staging: 'dwino-ai-staging',
  production: 'dwino-ai',
} as const;
export type Flavor = keyof typeof FLAVORS;
/** The database id every flavor uses (`AppConfig`). */
export const DATABASE_ID = 'default';
export function parseFlavor(value: string | undefined): Flavor {
  if (value === 'dev' || value === 'staging' || value === 'production') return value;
  throw new Error('Pass --flavor dev|staging|production');
}
/**
 * Opens the flavor's Firestore with application default credentials. With FIRESTORE_EMULATOR_HOST set, the Admin SDK
 * talks to the emulator instead, so scripts and tests never touch a real project by accident.
 */
export function openFirestore(flavor: Flavor, projectOverride?: string): Firestore {
  const projectId = projectOverride ?? FLAVORS[flavor];
  const name = `operator-${projectId}`;
  const app =
    getApps().find((a) => a.name === name) ??
    initializeApp(process.env.FIRESTORE_EMULATOR_HOST ? { projectId } : { projectId, credential: applicationDefault() }, name);
  return getFirestore(app, DATABASE_ID);
}
/** Reads `--name value` and `--flag` arguments. */
export function parseArgs(argv: string[]): Record<string, string | true> {
  const out: Record<string, string | true> = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (!a.startsWith('--')) continue;
    const next = argv[i + 1];
    if (next === undefined || next.startsWith('--')) out[a.slice(2)] = true;
    else {
      out[a.slice(2)] = next;
      i++;
    }
  }
  return out;
}
