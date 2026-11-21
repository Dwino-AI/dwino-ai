// Compares `config/credits` with Remote_Config for a flavor. Exits 1 on any difference. Usage:
//   npm run limits:check -- --flavor production [--from-defaults]
import { compare } from './limits.js';
import { openFirestore, parseArgs, parseFlavor } from './flavors.js';
import { fromDefaults, fromTemplate } from './remote-config.js';
const args = parseArgs(process.argv.slice(2));
const flavor = parseFlavor(args.flavor as string | undefined);
const db = openFirestore(flavor);
const config = args['from-defaults'] ? fromDefaults() : await fromTemplate(`operator-${db.app.options.projectId}`);
const snapshot = await db.doc('config/credits').get();
const differences = compare(snapshot.data(), config);
if (differences.length === 0) {
  console.log(`${flavor}: config/credits matches Remote_Config`);
} else {
  for (const d of differences) console.error(`${flavor}: ${d.field} is ${JSON.stringify(d.stored)}, expected ${JSON.stringify(d.expected)}`);
  process.exit(1);
}
