import { writeFileSync, readFileSync, rmSync } from 'node:fs';
import { setTimeout as sleep } from 'node:timers/promises';
import { env } from '$env/dynamic/private';

// The app never runs git itself. It writes SYNC_REQUEST_FILE, which a systemd
// path unit watches to start the recipes sync service. That service writes
// SYNC_STATUS_FILE ("ok" or "error") when it finishes. With neither variable set
// (e.g. `npm run dev`) there is nothing to sync, and a refresh just re-reads the files.
const REQUEST_FILE = env.SYNC_REQUEST_FILE || null;
const STATUS_FILE = env.SYNC_STATUS_FILE || null;
const TIMEOUT_MS = 60_000;
const POLL_MS = 500;

export type SyncResult = 'synced' | 'reloaded';

export class SyncError extends Error {}

let inFlight: Promise<SyncResult> | null = null;

/** Requests a sync of the recipes repo and waits for it. Concurrent callers share one request. */
export function syncRecipes(): Promise<SyncResult> {
	inFlight ??= runSync().finally(() => (inFlight = null));
	return inFlight;
}

async function runSync(): Promise<SyncResult> {
	if (!REQUEST_FILE || !STATUS_FILE) return 'reloaded';

	// Clear the last result so any status we read below is from this request's sync.
	rmSync(STATUS_FILE, { force: true });
	writeFileSync(REQUEST_FILE, `${Date.now()}\n`);

	const deadline = Date.now() + TIMEOUT_MS;
	while (Date.now() < deadline) {
		await sleep(POLL_MS);
		const status = readStatus(STATUS_FILE);
		if (status === 'ok') return 'synced';
		if (status !== null) throw new SyncError('Recipe sync failed');
	}
	throw new SyncError('Recipe sync timed out');
}

function readStatus(path: string): string | null {
	try {
		return readFileSync(path, 'utf-8').trim();
	} catch {
		return null;
	}
}
