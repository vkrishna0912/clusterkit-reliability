# ApplicationSets (phase 3)

An ApplicationSet with a cluster generator will live here. It selects cluster Secrets labelled `clusterkit/managed=true` (written by ClusterKit's runner when a managed cluster becomes READY) and deploys to each one:

- Argo Rollouts
- Alloy (pushes telemetry to the hub)
- the sample app

Nothing here yet: see docs/roadmap.md.
