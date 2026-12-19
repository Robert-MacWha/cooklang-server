<script lang="ts">
	import './layout.css';
	import favicon from '$lib/assets/favicon.svg';
	import RefreshButton from '$lib/components/RefreshButton.svelte';

	let { children } = $props();
</script>

<svelte:head><link rel="icon" href={favicon} /></svelte:head>
<div class="min-h-screen bg-slate-50">
	<header class="flex items-center justify-between border-b border-slate-200 bg-white px-4 py-2">
		<a href="/" class="text-sm font-semibold tracking-wide text-slate-700 uppercase">Recipes</a>
		<RefreshButton />
	</header>
	{@render children()}
</div>
