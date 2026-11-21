// Writes `config/credits` for a flavor from Remote_Config. Usage:
//   npm run limits:seed -- --flavor dev --daily-spend-micro 20000000 [--from-defaults] [--dry-run]
import { buildLimits } from './limits.js';
import { openFirestore, parseArgs, parseFlavor } from './flavors.js';
import { fromDefaults, fromTemplate } from './remote-config.js';
const args = parseArgs(process.argv.slice(2));
const flavor = parseFlavor(args.flavor as string | undefined);
const spend = Number(args['daily-spend-micro']);
if (!Number.isSafeInteger(spend)) throw new Error('Pass --daily-spend-micro <micro-credits per user per day>');
const db = openFirestore(flavor);
const config = args['from-defaults'] ? fromDefaults() : await fromTemplate(`operator-${db.app.options.projectId}`);
const limits = buildLimits(config, spend);
console.log(`${flavor}: config/credits <-`, limits);
if (args['dry-run']) process.exit(0);
await db.doc('config/credits').set(limits);
console.log('written');
