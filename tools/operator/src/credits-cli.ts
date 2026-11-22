// Review credit requests and grant credits (Admin SDK, outside the Security_Rules).
//   npm run credits -- list     --flavor <f>
//   npm run credits -- approve  --flavor <f> --workspace <wid> --credits <n> [--attempt <n>] [--note <text>]
//   npm run credits -- reject   --flavor <f> --workspace <wid> [--attempt <n>] [--note <text>]
//   npm run credits -- grant    --flavor <f> --workspace <wid> --credits <n> --reason grant_promo|grant_adjustment|grant_teacher|grant_purchase --id <grant-id>
// approve and grant print the shortfall recorded since the last grant; add --net-shortfall to deduct it from the amount.
// Amounts are given in credits (up to 6 decimals) and stored in micro-credits.
import { approveRequest, creditsToMicro, grantCredits, listPending, netOfShortfall, rejectRequest, shortfallSinceLastGrant, type GrantReason } from './grants.js';
import { openFirestore, parseArgs, parseFlavor } from './flavors.js';

const [command, ...rest] = process.argv.slice(2);
const args = parseArgs(rest);
const db = openFirestore(parseFlavor(args.flavor as string | undefined));
const str = (name: string) => (typeof args[name] === 'string' ? (args[name] as string) : undefined);
const need = (name: string) => str(name) ?? (() => { throw new Error(`--${name} is required`); })();
/** The amount to grant: shows the recorded shortfall and deducts it when --net-shortfall is set (Requirement 53.15). */
async function amountFor(workspaceId: string): Promise<number> {
  const amount = creditsToMicro(need('credits'));
  const shortfall = await shortfallSinceLastGrant(db, workspaceId);
  if (shortfall > 0) console.log(`shortfall since the last grant: ${shortfall} micro-credits${args['net-shortfall'] ? ' (deducted)' : ' (use --net-shortfall to deduct it)'}`);
  return args['net-shortfall'] ? netOfShortfall(amount, shortfall) : amount;
}
const attempt = str('attempt') === undefined ? undefined : Number(str('attempt'));

switch (command) {
  case 'list': {
    const pending = await listPending(db);
    if (pending.length === 0) console.log('No pending credit requests.');
    for (const r of pending) {
      console.log(`${r.updatedAt?.toISOString() ?? '-'}  ${r.workspaceId}  attempt ${r.attempt}  requester ${r.requesterId}`);
      console.log(`    purpose: ${r.purpose}`);
      if (r.organization) console.log(`    organization: ${r.organization}`);
    }
    break;
  }
  case 'approve': {
    const r = await approveRequest(db, need('workspace'), await amountFor(need('workspace')), { expectedAttempt: attempt, note: str('note') });
    console.log(r.applied ? `approved attempt ${r.attempt}; balance now ${r.balanceAfterMicro} micro-credits` : `attempt ${r.attempt} was already approved; nothing changed`);
    break;
  }
  case 'reject': {
    const r = await rejectRequest(db, need('workspace'), { expectedAttempt: attempt, note: str('note') });
    console.log(r.applied ? `rejected attempt ${r.attempt}` : `attempt ${r.attempt} was already rejected; nothing changed`);
    break;
  }
  case 'grant': {
    const r = await grantCredits(db, {
      workspaceId: need('workspace'),
      amountMicro: await amountFor(need('workspace')),
      reason: need('reason') as Exclude<GrantReason, 'grant_request'>,
      grantId: need('id'),
    });
    console.log(r.applied ? `granted; balance now ${r.balanceAfterMicro} micro-credits` : `grant ${r.entryId} was already applied; nothing changed`);
    break;
  }
  default:
    console.error('Commands: list, approve, reject, grant (see the header of src/credits-cli.ts)');
    process.exit(2);
}
