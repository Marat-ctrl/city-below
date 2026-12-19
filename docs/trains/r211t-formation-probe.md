# R211T fixed formation: isolated fixture

This diagnostic is offline, with no scheduled service or renderer connections.
It uses the existing moving gangway implementation and no extra asset import.

```sh
"$GODOT" --headless --path . --script res://tests/network_r211t_formation_probe.gd
"$GODOT" --headless --path . --script res://tools/rail/replay_r211t_formation.gd -- /tmp/g-swept-audit.json 2
```

## Model

The selected road is a chainage-to-Vector3 function, not assumed physically
unit-speed. It must not be sampled beyond verified limits. Fit the distance
between each pair of axle contacts to **2.0828 m**, use the rail chord for the
bogie's rotation and its midpoint for its center. Fit the distance between two
of these bogie centers to **13.589 m** and use their chord for the rigid body.
Keep the center vehicle anchored at the scheduled physical midpoint; solve two
other cars on each side.

The R211T export builds its draft-gear center at **8.70 m** from each vehicle
center and **0.79 m** above rails, and a straight mating face at **9.2202 m**.
Each additional car's stationing solves the distance between the two fixed
draft-gear centers to **1.0404 m**. This gives two constant **0.5202 m** half
links meeting at a common articulation point. No mesh scale or wheelbase change
is used. The existing baked shanks/heads do not rotate themselves: their
rigid_head_error is separately measured, and the renderer would need to
split/replace those parts to put the two swiveling halves at the solved points.

Separate checks bound tread residual, truck and drawbar articulation,
a separating plane between the complete adjacent body envelopes, and the
existing public gangway floor. The solver returns no poses if any one car or
joint cannot fit. These are conservative **game** tolerances; public MTA
centerlines do not supply wheel/vehicle acceptance limits.

## Runtime integration points

1. Call Formation.solve(selected_road, physical_middle, verified_limits)
   once per projected service head/physics tick, for the explicit five-car
   R211T only. Physical middle = head.distance minus direction * 2 * car_pitch.
   Pass the actual side/turnout rail via NetworkService._track_point, not an
   overview or nearest road. Stable canonical index 0 is high chainage, index 4
   low chainage, and basis Z points toward the next physical index. Reverse
   presentation order and travel-facing basis when needed; never change rider
   or serial physical IDs on a reversal.
2. Publish the exact same solver poses to _physical_car_poses, ride_state,
   _payload and berth/skip checks, or render/collision/boarding will disagree.
   Cache once on the current head sample (rail/turnout, center, tick), and
   share it with ride/world-feet, doors, arrival qualification, collision,
   _payload car_samples and train_draw. Reuse snapshot across multiple render
   calls in the same tick; if smoothing is wanted, solve at the interpolated
   **chainage**, not independently blend five poses off the rail. Invalidate
   the cache on corridor rebuild or road identity change, not camera changes.
3. Present cars[i].high.frame and cars[i].low.frame directly to the detailed
   renderer by physical index, not using the old index*pitch bogie offset.
   In canonical frame the high bogie belongs to Front unless the model is the
   flipped A end; swap/reorient only the assets, not physical frames. Render
   actual truck frames in the near tier and preferably instance them separately
   in mid tier. Far hull-only or a fixed, inexpensive visual approximation
   is acceptable only when nobody can reach or observe the joints closely;
   never use far-level geometry for player collision.
4. Trim/hide baked inner treads, fit the moving deck/collision and half liners
   from the same Gangway.fit snapshots, and draw the articulated half-links
   joints[i].a/pin/b. Stock heads and draft gear stay their original size.
   Do not use the baked flat bridge as a fallback for an open moving joint.
   Until mobile shell liners exist, either keep R211T out of passenger service
   or keep a verified closed visible barrier at the ends, with no gangway
   collision or through-walking claimed. When a running joint unexpectedly
   becomes unfit, hold at the last certified rail position and keep any rider
   on that last certified deck, block boarding/dispatch. Do not silently jump
   to nominal positions, snap the rider into another car, or drive out of an
   invalid interval and reappear.
5. Before enabling, verify both road sides, every dwell plus physical
   turnback and handoff, and dense swept envelopes against decks, parallel
   roads, station throats and shown rail heads. Use a spacing no greater than
   **0.25 m** near complex geometry and check interpolated time steps at
   movement discontinuities. Capacity stays five. Recheck two whole loops and
   walking both ways on all joints while moving. Rail coverage and dispatch
   spacing should reserve for the true solved end positions, not just nominal
   center offsets; route geometry and timetable still determine when it is safe
   to run. Store the known unusable intervals before scheduling so there is no
   certification surprise with a moving train.

## Evidence

- Synthetic 98 m left and right arcs with variable ~3% grade:
  maximum body pivot residual **0.9 mm**, tread residual **8.3 mm**,
  rigid nominal drawbar length residual **18.0 mm** versus solved **0.2 mm**,
  adjacent shell clearance **216 mm**, and body movement at .25 m clock
  step **≤.2496 m**. Rigid, unswiveled baked heads still differ up to **7.1 mm**
  even here. Constant-level analytical circle fixture is accepted at
  **78.236 m** and rejects **78.234 m**; the practical minimum is more
  conservative where curvature, grade, deck, or noise changes quickly.
- The same rider walks all four moving seams, turns back and returns to the
  starting vehicle without re-placement. Worst movement relative to the deck
  is .140002 m for a .14 m input increment.
- This solver does not make the G ready. Screening two 2 m archived rendered
  road samples from the Greenpoint–Bedford stage (not the integrated F25/F26
  layout) fitted **7,295/8,407** and **7,240/8,407** respective samples. Many
  rejects remain around Hoyt and the southern Culver approach. The archive is
  only a 2 m polyline approximation, with a 51 m endpoint exclusion for this
  sweep; use native rail and terminal models for certification.
