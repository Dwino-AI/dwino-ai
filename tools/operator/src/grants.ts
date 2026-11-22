import { FieldValue, Timestamp, type Firestore, type Transaction } from 'firebase-admin/firestore';

/** Reason codes of credit grants (Requirement 10.5, 10.8). */
export const GRANT_REASONS = ['grant_request', 'grant_purchase', 'grant_teacher', 'grant_promo', 'grant_adjustment'] as const;
export type GrantReason = (typeof GRANT_REASONS)[number];

export interface PendingRequest {
  workspaceId: string;
  requesterId: string;
  purpose: string;
  organization?: string;
  attempt: number;
  createdAt?: Date;
  updatedAt?: Date;
}

export interface GrantOutcome {
  /** False when the same grant had already been applied (a repeated run). */
  applied: boolean;
  balanceAfterMicro: number;
  entryId: string;
}

const MAX_GRANT_MICRO = 1_000_000_000_000; // 1 000 000 credits, a guard against typos

function checkAmount(amountMicro: number) {
  if (!Number.isSafeInteger(amountMicro) || amountMicro <= 0 || amountMicro > MAX_GRANT_MICRO) {
    throw new Error(`amount must be a positive integer of micro-credits up to ${MAX_GRANT_MICRO}`);
  }
}

/** The ledger entry id of the approval of [attempt] of the request of [workspaceId] (design: `cr-{wid}-{attempt}:grant`). */
export const requestGrantId = (workspaceId: string, attempt: number) => `cr-${workspaceId}-${attempt}`;

/** Pending requests, oldest first (index `creditRequests: status, updatedAt`). */
export async function listPending(db: Firestore, limit = 50): Promise<PendingRequest[]> {
  const snap = await db.collection('creditRequests').where('status', '==', 'pending').orderBy('updatedAt').limit(limit).get();
  return snap.docs.map((d) => {
    const data = d.data();
    return {
      workspaceId: d.id,
      requesterId: data.requesterId,
      purpose: data.purpose,
      organization: data.organization,
      attempt: data.attempt,
      createdAt: (data.createdAt as Timestamp | undefined)?.toDate(),
      updatedAt: (data.updatedAt as Timestamp | undefined)?.toDate(),
    };
  });
}

/**
 * Raises the balance and writes the grant entry inside [tx]. The entry id is deterministic, so a second run of the
 * same grant finds the entry and changes nothing. Reads happen before writes, as Firestore requires.
 */
async function applyGrant(
  db: Firestore,
  tx: Transaction,
  input: { workspaceId: string; requestId: string; amountMicro: number; reason: GrantReason; note?: string },
  extraWrites?: (balanceAfter: number) => void,
): Promise<GrantOutcome> {
  const entryId = `${input.requestId}:grant`;
  const entryRef = db.doc(`workspaces/${input.workspaceId}/ledger/${entryId}`);
  const balanceRef = db.doc(`workspaces/${input.workspaceId}/balance/current`);
  const [entry, balance, workspace] = await Promise.all([
    tx.get(entryRef),
    tx.get(balanceRef),
    tx.get(db.doc(`workspaces/${input.workspaceId}`)),
  ]);
  if (entry.exists) return { applied: false, balanceAfterMicro: entry.data()!.balanceAfterMicro, entryId };
  if (!workspace.exists || !balance.exists) throw new Error(`workspace ${input.workspaceId} has no balance`);
  const before = balance.data()!.availableMicro as number;
  const after = before + input.amountMicro;
  if (!Number.isSafeInteger(after)) throw new Error('balance would overflow');
  tx.create(entryRef, {
    type: 'grant',
    amountMicro: input.amountMicro,
    balanceAfterMicro: after,
    reason: input.reason,
    requestId: input.requestId,
    actorId: 'operator',
    createdAt: FieldValue.serverTimestamp(),
  });
  tx.update(balanceRef, { availableMicro: after, lastEntryId: entryId, updatedAt: FieldValue.serverTimestamp() });
  extraWrites?.(after);
  return { applied: true, balanceAfterMicro: after, entryId };
}

/**
 * Approves the current attempt of the request of [workspaceId] with [amountMicro]: raises the balance, writes the
 * ledger entry `cr-{wid}-{attempt}:grant` (reason `grant_request`) and marks the request approved, in one
 * transaction. Running it again for the same attempt changes nothing. [expectedAttempt] protects against approving a
 * resubmission that arrived after the operator looked at the list.
 */
export async function approveRequest(
  db: Firestore,
  workspaceId: string,
  amountMicro: number,
  opts: { expectedAttempt?: number; note?: string } = {},
): Promise<GrantOutcome & { attempt: number }> {
  checkAmount(amountMicro);
  const requestRef = db.doc(`creditRequests/${workspaceId}`);
  return db.runTransaction(async (tx) => {
    const request = await tx.get(requestRef);
    if (!request.exists) throw new Error(`no credit request for ${workspaceId}`);
    const data = request.data()!;
    const attempt = data.attempt as number;
    if (opts.expectedAttempt !== undefined && opts.expectedAttempt !== attempt) {
      throw new Error(`the request is now at attempt ${attempt}, not ${opts.expectedAttempt}; list again`);
    }
    const requestId = requestGrantId(workspaceId, attempt);
    if (data.status === 'approved') {
      const entry = await tx.get(db.doc(`workspaces/${workspaceId}/ledger/${requestId}:grant`));
      return { applied: false, balanceAfterMicro: entry.data()?.balanceAfterMicro ?? NaN, entryId: `${requestId}:grant`, attempt };
    }
    if (data.status !== 'pending') throw new Error(`the request is ${data.status}; only a pending request can be approved`);
    const outcome = await applyGrant(db, tx, { workspaceId, requestId, amountMicro, reason: 'grant_request' }, () => {
      tx.update(requestRef, {
        status: 'approved',
        grantedMicro: amountMicro,
        decidedAt: FieldValue.serverTimestamp(),
        ...(opts.note ? { decisionNote: opts.note } : {}),
      });
    });
    return { ...outcome, attempt };
  });
}

/** Rejects the current pending attempt with an optional note. A repeated run on a rejected request changes nothing. */
export async function rejectRequest(
  db: Firestore,
  workspaceId: string,
  opts: { expectedAttempt?: number; note?: string } = {},
): Promise<{ applied: boolean; attempt: number }> {
  if (opts.note !== undefined && opts.note.length > 500) throw new Error('the note is limited to 500 characters');
  const requestRef = db.doc(`creditRequests/${workspaceId}`);
  return db.runTransaction(async (tx) => {
    const request = await tx.get(requestRef);
    if (!request.exists) throw new Error(`no credit request for ${workspaceId}`);
    const data = request.data()!;
    const attempt = data.attempt as number;
    if (opts.expectedAttempt !== undefined && opts.expectedAttempt !== attempt) {
      throw new Error(`the request is now at attempt ${attempt}, not ${opts.expectedAttempt}; list again`);
    }
    if (data.status === 'rejected') return { applied: false, attempt };
    if (data.status !== 'pending') throw new Error(`the request is ${data.status}; only a pending request can be rejected`);
    tx.update(requestRef, {
      status: 'rejected',
      decidedAt: FieldValue.serverTimestamp(),
      ...(opts.note ? { decisionNote: opts.note } : {}),
    });
    return { applied: true, attempt };
  });
}

/**
 * Grants credits outside a request: promotion, adjustment or a Teacher_Workspace allocation. [grantId] makes the
 * grant idempotent: running the command again with the same id changes nothing.
 */
export async function grantCredits(
  db: Firestore,
  input: { workspaceId: string; amountMicro: number; reason: Exclude<GrantReason, 'grant_request'>; grantId: string },
): Promise<GrantOutcome> {
  checkAmount(input.amountMicro);
  if (!/^[A-Za-z0-9_-]{1,100}$/.test(input.grantId)) throw new Error('grant id: 1 to 100 letters, digits, - or _');
  if (!(GRANT_REASONS as readonly string[]).includes(input.reason) || input.reason === ('grant_request' as string)) {
    throw new Error(`reason must be one of ${GRANT_REASONS.filter((r) => r !== 'grant_request').join(', ')}`);
  }
  return db.runTransaction((tx) =>
    applyGrant(db, tx, { workspaceId: input.workspaceId, requestId: `op-${input.grantId}`, amountMicro: input.amountMicro, reason: input.reason }),
  );
}

/** Parses an amount in credits (up to 6 decimals) into micro-credits without floating-point rounding. */
export function creditsToMicro(value: string): number {
  if (!/^\d+(\.\d{1,6})?$/.test(value)) throw new Error('--credits takes a positive number with up to 6 decimals');
  const [whole, frac = ''] = value.split('.');
  return Number(whole) * 1_000_000 + Number(frac.padEnd(6, '0'));
}

/**
 * The sum of the shortfalls recorded on the debit entries of [workspaceId] since its latest grant (Requirement 53.15).
 * A shortfall is the part of a cost that the settlement could not charge because the balance had run out, which the
 * local credit check of the app allows in small amounts. Entries are read newest first and the scan stops at the
 * latest grant entry, so no extra index is needed.
 */
export async function shortfallSinceLastGrant(db: Firestore, workspaceId: string): Promise<number> {
  let total = 0;
  let cursor: FirebaseFirestore.QueryDocumentSnapshot | undefined;
  for (;;) {
    let q = db.collection(`workspaces/${workspaceId}/ledger`).orderBy('createdAt', 'desc').limit(200);
    if (cursor) q = q.startAfter(cursor);
    const page = await q.get();
    for (const d of page.docs) {
      const data = d.data();
      if (data.type === 'grant') return total;
      if (typeof data.shortfallMicro === 'number') total += data.shortfallMicro;
    }
    if (page.size < 200) return total;
    cursor = page.docs[page.size - 1];
  }
}

/** The amount to grant after deducting [shortfallMicro]; at least 1 micro-credit so the grant stays valid. */
export const netOfShortfall = (amountMicro: number, shortfallMicro: number) => Math.max(1, amountMicro - shortfallMicro);
