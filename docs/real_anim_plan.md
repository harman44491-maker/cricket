# Plan: real batting and bowling motion

Problem: the clips in `assets/players/actions/` are simple keyframes. The limbs move, but the motion is not real cricket. A GIF or video cannot be used, because it has no bones.

## Step 1 - Get the clip files

No site gives a real cricket clip without a login. These are the no-login options:

| Need | File | Source | Login | License |
|---|---|---|---|---|
| Batting / drive | CMU BVH, subject 143 (swing, baseball bat) | http://mocap.cs.cmu.edu (search "swing") | none | free for all uses |
| Bowling | CMU BVH, subject 143 or 115 (throw / pitch) | same site | none | free for all uses |
| Catch / field | CMU BVH, "throw", "catch" | same site | none | free for all uses |
| Run, idle | BVH from KinemIQ, first export | https://kinemiq.app/free-motion-capture-data | none on first export | CC BY |

The CMU files are `.asf` + `.amc`. Get the BVH copy from the cgspeed mirror: https://sites.google.com/a/cgspeed.com/cgspeed/motion-capture/the-motionbuilder-friendly-bvh-conversion-release-of-cmus-motion-capture-database

If a real cricket motion is needed, two free cricket clips need a free account:
- Cricket bowling, 4 s, FBX / GLB: https://cosindra.ai/motionsmith/motions/cricket-bowl
- Free "Cricket Bowling Animations Pack" (8 clips): https://assetstore.unity.com/packages/3d/animations/cricket-bowling-animations-pack-8-cricket-bowling-animations-281523

## Step 2 - Convert and retarget

1. Put the BVH files in `assets_src/anim/` (not in the Godot import folder).
2. Run Blender 3.6 headless with a script that:
   - imports the BVH,
   - maps each BVH joint to the matching bone name of our model (`mixamorig_Hips_01`, `mixamorig_LeftArm_010`, ...). The map is the only data the script needs.
   - writes the move onto our `batter.glb` armature as a new action,
   - exports FBX with the same bone names.
3. Copy the FBX into `assets/players/actions/`.
4. Run `--headless --import`, then add the clip name to `GlbAnim.FBX_SRC` in `scripts/glb_anim.gd`. The existing retarget code then puts it on the game model.

Our bone names come from `scripts/glb_anim.gd` (`BONE` map, 49 bones, Mixamo names).

## Step 3 - Test

1. `tests/contact_probe.gd` - prints the time the bat moves fastest. Put that time in `GlbAnim.CONTACT_T`.
2. `tests/pose_check.gd` - writes `user://pose_<clip>.png` for every clip. Check the pose with the eye.
3. `-- --capture-actions --auto-play --auto-match` - writes `user://act_contact.png`, `act_release.png` for the real match camera.
4. `-- --auto-play --auto-match --capture` - prints `fps=` for each stage. Target 60.

## Step 4 - Keep or drop

Keep a new clip only if the pose sheet and the match screenshot both look right. Otherwise keep the old clip and try the next file.

## Notes

- Bone count and names must match 49/49. If a file has another rig, retarget in Blender, not in Godot.
- All clips are 30 fps. Our game reads time in seconds, so fps does not matter.
- Credit: CMU data is free for all uses. KinemIQ needs a credit line in the README.
