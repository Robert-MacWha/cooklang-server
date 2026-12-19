<script lang="ts">
	import { refresh } from '$lib/refresh.svelte';

	let busy = $state(false);
	let failed = $state(false);

	async function onclick() {
		busy = true;
		failed = false;
		try {
			const r = await fetch('/api/refresh', { method: 'POST' });
			failed = !r.ok;
		} catch {
			failed = true;
		} finally {
			busy = false;
			// Re-fetch even on failure: a sync that failed partway may still have changed files.
			refresh.version++;
		}
	}
</script>

<button
	type="button"
	{onclick}
	disabled={busy}
	title={failed ? 'Refresh failed' : 'Refresh recipes'}
	class="flex h-8 items-center gap-1.5 rounded-lg px-2 text-sm text-slate-600 hover:bg-slate-100 disabled:opacity-60"
	class:text-red-600={failed}
>
	<svg
		viewBox="0 0 24 24"
		fill="none"
		stroke="currentColor"
		stroke-width="2"
		stroke-linecap="round"
		stroke-linejoin="round"
		aria-hidden="true"
		class="h-4 w-4"
		class:animate-spin={busy}
	>
		<path d="M21 12a9 9 0 1 1-2.64-6.36" />
		<path d="M21 3v6h-6" />
	</svg>
	{busy ? 'Refreshing…' : failed ? 'Refresh failed' : 'Refresh'}
</button>
