// Daily fraud-monitoring report: compares the model usage of the project with the credits debited in the ledgers.
//   npm run anomaly:check -- --flavor production --usage usage.csv [--from-defaults]
// usage.csv has one `YYYY-MM-DD,micro-credits` line per UTC day: the day's Firebase AI Logic usage priced with the
// Price_Table (see README.md). Exits with 1 when any day falls below `anomalyRatioMin`, so a scheduler can alert.
import { readFileSync } from 'node:fs';
import { evaluateDay, debitedOn, parseUsageCsv } from './anomaly.js';
import { openFirestore, parseArgs, parseFlavor } from './flavors.js';
import { anomalyRatioMin } from './remote-config.js';
const args = parseArgs(process.argv.slice(2));
const flavor = parseFlavor(args.flavor as string | undefined);
if (typeof args.usage !== 'string') throw new Error('Pass --usage <file.csv>');
const db = openFirestore(flavor);
const min = await anomalyRatioMin(args['from-defaults'] ? undefined : `operator-${db.app.options.projectId}`);
const usage = parseUsageCsv(readFileSync(args.usage, 'utf8'));
let alerts = 0;
for (const day of [...usage.keys()].sort()) {
  const report = evaluateDay(day, await debitedOn(db, day), usage.get(day)!, min);
  const ratio = report.ratio === null ? 'n/a' : report.ratio.toFixed(3);
  console.log(`${report.alert ? 'ALERT' : 'ok   '} ${day} debited=${report.debitedMicro} usage=${report.usageMicro} ratio=${ratio} (min ${min})`);
  if (report.alert) alerts++;
}
if (alerts > 0) process.exit(1);
