# Movement phase 1 | blocked on preflight

PlotService and AdminService changed. The live relocations and movement overrides in both diffs must be reviewed before applying thresholds.

- **A:** aggregate log-only coherent ground windows. Follow-up 7's two-second envelope is 73 studs for unmounted sprint, 95.5/103/110.5 for rides at 35/38/41 studs per second. Never enforce these thresholds.
- **B:** add trusted destination, seat and character transitions first. Compare seated player motion relative to the actual seat (14/10 straight jeepney/tricycle speeds), exempt authoritative travel and plot relocations, reset at cashier freeze/unfreeze, and account for preview pivots, latency and streaming. Travel may legitimately move about 559 studs before landing offsets.

Approve current baselines and choose which transitions to instrument. Synthetic tests must cover every documented mode plus respawn, late sampling and seat changes. Later calibrate isolated Play with anonymous counters. No code/test/install for this package.
