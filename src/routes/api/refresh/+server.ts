import { error, json } from '@sveltejs/kit';
import { syncRecipes, SyncError } from '$lib/server/sync';

export async function POST() {
	try {
		return json({ status: await syncRecipes() });
	} catch (e) {
		if (e instanceof SyncError) error(502, e.message);
		throw e;
	}
}
