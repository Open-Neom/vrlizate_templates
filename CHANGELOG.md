# Changelog

## Unreleased (flutter_scene 0.25.1) - 2026-12-22

* Upgraded to `flutter_scene ^0.25.1` (right-handed coordinates).
* Wired `@RecordUse()`-compatible `VrPbrDefinitions` (`clearcoat`, `sheen`, `transmission`, etc.) across `VrMaterialKit` presets.
* Hid `flutter_scene`'s `LatheGeometry` in `VrNatureKit` and `VrShapeTemplates` to preserve `vrlizate_scene`'s procedural `LatheGeometry` API.

## 1.0.0

* Initial official release of `vrlizate_templates` (VRlizate SDK Module #27).
* Added `VrMaterialKit` with 12+ one-line PBR material presets, tint palette-swapping, and async ASTC/KTX2 procedural surface dressing via `PbrTextureLibrary`.
* Added `VrShapeTemplates` wrapping `TubeGeometry`, `ExtrudeGeometry`, `RibbonGeometry`, `LatheGeometry`, FBM-displaced organic rocks, slope/elevation splat-blended heightmap terrains, and 3D extruded vector typography (`text3D`).
* Added `VrMotionKit` (`VrMotionController`, `VrFloatBobTrack`, `VrSpinTrack`, `VrOrbitTrack`, `VrPulseEmissiveTrack`, `VrFlickerEmissiveTrack`, `VrHingeJointTrack`, `VrWindSwayTrack`) with zero-GC updates and distance-based LOD throttling.
* Added `VrNatureKit` (`tree` in 5 styles, `rockCluster`, `brazierTorch`, `campfire`, and `VrDistancePropPool` for dense worlds).
* Added `VrPropKit` (`treasureChest`, `wallLever`, `hologramPedestal`, `portalArch`, `weaponRack`, `floatingSign3D`).
* Added `VrRoomKit` with 6 turnkey 3D VR room templates (`sciFiHangar`, `torchDungeon`, `glacialSanctuary`, `grandmasterLibrary`, `zenPavilion`, `minimalistGallery`).
