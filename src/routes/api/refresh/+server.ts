import { error, json } from '@sveltejs/kit';
import { syncRecipes } from '$lib/server/sync';

export async function POST() {
	try {
		await syncRecipes();
	} catch (e) {
		console.error('Recipe sync failed:', e);
		error(502, 'Recipe sync failed');
	}
	return json({ ok: true });
}
