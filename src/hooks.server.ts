import type { ServerInit } from '@sveltejs/kit';
import { startPeriodicSync } from '$lib/server/sync';

export const init: ServerInit = () => {
	startPeriodicSync();
};
