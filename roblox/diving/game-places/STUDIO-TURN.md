# The Studio turn for the videos of the seventeen places

## Done on Dec 30 (playtest file only)
Everything below ran: the 54 uploads, the newest installer, the film of all seventeen places. The place file was saved and closed.

- Highest quality: 59 to 60 fps in fourteen places; H 57, B 54, N 44 (land and terrain behind the walls). Lowest: 60 in all.
- Test game memory: 17,700 to 18,900 MB before the repairs, 15,500 to 16,170 MB after (the old map was taken out too).
- Opaque block parts hide what stands behind them, an EditableMesh does not. EditableMesh needs `FixedSize = true`, or the memory budget runs out.
- SmoothPlastic makes white sun glints on the flat faces of the sand: the meshes are Sand.
- Studio's recorder stops after 30 seconds: one place for each recording.
- Not checked in the game: finds on the ground, hands on the edge, her blow on a diver, two players.

Playtest file only, never main. Needs the user's yes to `UPLOADS.md` and a free PC. About 60 minutes, an estimate: 5 copy and installer, 20 imports and glow pictures, 10 arranging and first look, 15 light and glow strength, 10 two film runs.

1. Save a copy of the playtest file. Run `install_diving.lua` (goes straight over the older versions). The sea must be in the file.
2. Import `Place_I.glb` and `Sea_ray.glb` alone: unit Studs, nothing merged, keep names. Run `arrange_places.lua`. It touches nothing and says what is wrong if a size, a place or a bone differs. Stop at any moderation notice.
3. Import the other 24 files and the 28 pictures of `glow/`. Put the numbers of the glow pictures into `GLOW` at the top of `arrange_places.lua` and run it again. An empty number only leaves that mesh without its own light.
4. Set noon and clear weather (F2). Play. F2, tab Diving: "Go" to The Drowned Street and The Black Plain. Compare with `diving/pictures/round-7` and `round-8`.
   - Too bright or dull lamps: `STRENGTH` in the arranger, `EmissiveStrength` works while playing.
   - Water closes too early or late: `VEIL.Full` in DiveLook. Top and bottom shade: `VEIL.Bright`, `VEIL.Dark`.
   - A swimmer cannot get through a gap: collision of that mesh (PreciseConvexDecomposition).
5. F2, "Film the places under the sea", All: 17 places, 13 seconds each, black between them, about 5 minutes, HUD hidden, Backspace stops it. First run WITHOUT recording: the output gives fps, slowest hundredth and longest frame for each place. Copy those lines. Second run with recording.
6. One place again: "Film" in its own row.
7. F2, Spawn each of the nine animals once.
8. Quality Lowest: film again for the readings if time is left.

Not proven until then: real frame rates, how the import turns files (the arranger handles both), emissive masks on a skinned mesh, memory with all pictures loaded, ScaleTo on bones.
The finds are laid for the new models (`DivePlaceFinds.lua`, 155 in sixteen places) and take over by themselves once `ReplicatedStorage.DivePlaces` is there. Look at ten of them in Play: on the ground, not in it, and within an arm's reach.
