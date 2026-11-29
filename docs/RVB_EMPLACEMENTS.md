# TIF on RVB emplacement guns (TIF 0.38.91)

User, 2026-11-28: three Workshop addons, "[RVB] NPC Emplacement Gunner AI (W.I.P)", "[RVB] Realistic Animated
Emplacement Weapons" and "Realistic Vehicles Base (RVB) + Boats Update": "do we have compatibility?", then "Yes,
build it".

Status: built, harness-tested offline (tools/harness/rvb.lua 43/43), **not yet seen in game**.

## What was wrong before

- TIF soldiers could never man an RVB gun: the gunner pack only mounts entities that pass `npc:IsNPC()`, and TIF
  soldiers are NextBots.
- An HL2 / VJ NPC on an RVB gun shot every TIF soldier, allies too: the pack's target check ends in "any NextBot is
  hostile" (sv_rvb_npc_emplacements.lua:862) and never asks TIF who's on which side.

## What TIF does now (only when RVB + the emplacement pack are installed)

- **Claiming a gun:** an engaged or alerted soldier, at most every 2 s with a 70% chance, looks for a free upright RVB
  emplacement within 900 u whose arc covers his target at 250-5000 u (15000 for indirect guns). The nearest wins;
  one soldier per gun. Not leaders, bombers, medics, soldiers in vehicles / prone / downed / CQB / on a launcher,
  broken morale, or a squad on a "follow" order (your own squad following you). He leaves cover and runs to the seat
  (move tag "rvb": no squad leash, no formation spread); gives up after 12 s or if the gun gets taken.
- **On the gun:** the soldier is parented to the gun at the seat, frozen, not solid, his own TIF body hidden. RVB gets
  a stand-in gunner entity (`tif_rvb_gunner`) carrying his visible faction model, skin, bodygroups and modular parts,
  so RVB's own Squad gunner animations (mount, aim, reload) play on the right body. RVB treats the soldier as the
  operator, so the gun's rounds are credited to him.
- **Shooting:** aims at a visible enemy (with lead on moving targets and aim error from his archetype spread and
  suppression), fires only once the barrel is on target, in 0.6-1.6 s bursts with 0.5-1.2 s pauses (single shots
  every 1.4-2.6 s on guns under 120 rpm). Keeps suppressing the last known spot for 4 s after losing sight. Holds
  fire while a friendly soldier or player is in the line of fire (or within 300 u of the impact for lobbed / indirect
  guns). MK19 / SPG-9 / Hell Cannon get his aim point through RVB's own lob / indirect code.
- **Getting off:** an enemy he can see closes inside 600 u outside the gun's arc (flanked), no target in the arc for
  6 s, nothing to shoot for 25 s, the gun is wrecked / tipped over / deleted, his morale breaks, he's downed, or a
  friendly player presses Use on the gun (the player then gets on). 20 s before he'll man a gun again.
- **Getting hit:** RVB's own gunner hit test (rounds that reach the drawn gunner, head x2) damages the stand-in, which
  passes it to the soldier. No pain clips while seated; killed on the gun he ragdolls from the seat.
- **Ammo:** spare belts topped up (`tif_rvb_ammo 1`); with 0 he leaves the gun when it's dry.
- **HL2 / VJ gunners from the NPC pack:** their rounds no longer hurt TIF soldiers on their own side (TIF.Relation
  ally). Their bullets still fly at them (the pack's targeting can't be changed from outside).

## Settings

| cvar | default | |
|---|---|---|
| `tif_rvb` | 1 | TIF soldiers man RVB emplacements |
| `tif_rvb_ammo` | 1 | endless spare belts for TIF gunners |

Numbers (distances, bursts, timings) are at the top of `compat/sv_rvb.lua` (TIF.RVB).

## Files

- New: `addon/lua/tif/compat/sv_rvb.lua` (TIF.RVB: Consider, Think, Mount, Dismount), `addon/lua/tif/compat/cl_rvb.lua`
  (modular parts drawn on RVB's gunner body; Hell Cannon kneel fallback), `addon/lua/entities/tif_rvb_gunner.lua`
  (the stand-in), `tools/harness/rvb.lua`.
- Base edits: `autorun/tif_init.lua` (loads the two files), `npc/sv_brain.lua` (first branch of the state chain while
  going to / on a gun; RVB.Consider in engage and alerted), `npc/sv_move.lua` (tag "rvb" leash / spread exempt),
  `npc/cl_body.lua` (TIF body hidden while NW2 `tif_rvb`), `npc/sv_crowd.lua` (seated gunners never nudged).
  Backups: K:\jimmyproject\_addon_backups\2026-11-28_pre_rvb\.
- RVB itself is not changed. TIF wraps, per gun, `VehicleThink`, `RVBWeaponAimPos`, `RVBWeaponTrigger` and
  `EmpAimPoint` (chaining whatever was there, including the NPC pack's), and `RVB.WeaponOperator` once.

## To check in game

1. A soldier runs to an M2, mounts, and RVB's gunner looks like his faction (helmet / head parts on modular factions).
2. He tracks and bursts at you; stops when an ally walks in front.
3. Flank him: he gets off and fights. Shoot him on the gun: damage lands, he ragdolls from the seat.
4. Press Use on an allied gunner's gun: he gets off and you get on.
5. MK19 / Hell Cannon: lobbed rounds land near the target; Hell Cannon gunner kneels (no T-pose).
6. Faction models that need TIF's retarget (non-ValveBiped rigs) may look stretched on RVB's gunner: RVB bonemerges
   the visible model onto its own ValveBiped proxy.

Not built: calm guards manning guns on their post without a contact (only engaged / alerted soldiers claim guns).
