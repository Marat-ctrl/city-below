# Station evidence index

The [CSV](station-evidence-index.csv) indexes the 496 public station records in the game's source data. The table has 79 photo-backed records, 74 documented Manhattan layouts, 9 documented public layouts elsewhere, 15 historical layout records, 23 records with official public level information, and 296 with structure type only. These describe sources, not completed 3D stations.

Public-entry counts are at the **complex** level. Two station rows inside the same complex repeat that count. The archived pins column is a count of candidate game entrances, not exact installed doors or real-world availability. The separate displacement column identifies archived landings more than one meter from their official position. New hand-verified paths and revised station interiors are described in the dated handoff rather than silently promoted by this table.

Regenerate with `python3 station_source/station_evidence_index.py`.
