/** Bumped after a manual refresh. Pages read it in their fetch effects so they re-fetch. */
export const refresh = $state({ version: 0 });
