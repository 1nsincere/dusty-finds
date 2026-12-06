# Detached Studio test results

Dusty Finds: Restore & Sell (113871213495650), Edit mode. The place had 62427 descendants before and 62427 afterward. Each run used a new detached hierarchy, fresh ModuleScripts, fake players, clock, scheduler, remotes and in-memory data.

## Installed v14 baseline (5/10)

```text
PASS first loading request waits
FAIL same-player duplicate returns without queuing | second=waiting, state=suspended
PASS second player waits independently
FAIL original request returns one snapshot | snapshot reads=2
PASS disconnect cancels a waiting request
PASS request after disconnect cancellation can return
FAIL snapshot exception returns nil without escaping | protected=false
PASS request slot is usable after snapshot exception
FAIL ProfileStore error emits only the generic diagnostic | synthetic fields leaked=true
FAIL ProfileStore overwrite emits only the generic diagnostic | synthetic fields leaked=true
```

## Combined v14 candidate (10/10)

```text
PASS first loading request waits
PASS same-player duplicate returns without queuing | second=nil, state=dead
PASS second player waits independently
PASS original request returns one snapshot | snapshot reads=1
PASS disconnect cancels a waiting request
PASS request after disconnect cancellation can return
PASS snapshot exception returns nil without escaping | protected=true
PASS request slot is usable after snapshot exception
PASS ProfileStore error emits only the generic diagnostic | synthetic fields leaked=false
PASS ProfileStore overwrite emits only the generic diagnostic | synthetic fields leaked=false
```
