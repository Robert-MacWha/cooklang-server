import { execFile } from 'node:child_process';
import { mkdirSync } from 'node:fs';
import { promisify } from 'node:util';
import { env } from '$env/dynamic/private';
import { RECIPES_DIR } from '$lib/server/recipes';

const run = promisify(execFile);

// With no RECIPES_REPO (e.g. `npm run dev`), recipes are just read from RECIPES_DIR as-is.
const REPO = env.RECIPES_REPO || null;
const REF = env.RECIPES_REF || 'main';
const INTERVAL_MINUTES = Number(env.SYNC_INTERVAL_MINUTES || 60);
const GIT_TIMEOUT_MS = 60_000;

let inFlight: Promise<void> | null = null;

/** Hard-resets RECIPES_DIR to REF of REPO. Concurrent callers share one sync. */
export function syncRecipes(): Promise<void> {
	inFlight ??= runSync().finally(() => (inFlight = null));
	return inFlight;
}

async function runSync(): Promise<void> {
	if (!REPO) return;
	const git = (...args: string[]) =>
		run('git', ['-C', RECIPES_DIR, ...args], { timeout: GIT_TIMEOUT_MS });

	// Fetching by URL instead of a named remote covers both the first run and a changed repo.
	mkdirSync(RECIPES_DIR, { recursive: true });
	await git('init', '--quiet');
	await git('fetch', '--quiet', '--depth', '1', REPO, REF);
	await git('reset', '--quiet', '--hard', 'FETCH_HEAD');
	await git('clean', '--quiet', '-fdx');
}

/** Syncs now and then every SYNC_INTERVAL_MINUTES. Failures are logged and retried on the next tick. */
export function startPeriodicSync() {
	if (!REPO) return;
	const tick = () => syncRecipes().catch((e) => console.error('Recipe sync failed:', e));
	tick();
	if (INTERVAL_MINUTES > 0) setInterval(tick, INTERVAL_MINUTES * 60_000);
}
