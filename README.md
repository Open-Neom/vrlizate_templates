# vrlizate_templates

High-level **3D VR object, PBR material, procedural shape, nature, interactive prop, zero-GC animation, and turnkey room templates** for **VRlizate SDK** (`flutter_scene` + `vrlizate_scene`).

Build atmospheric, interactive VR worlds in **tens of lines of Dart** instead of hand-coding raw cuboids, vertex buffers, and `math.sin` loops.

---

## Included Template Kits

| Kit | Purpose | Highlights |
| :--- | :--- | :--- |
| **`VrMaterialKit`** | One-line PBR materials + ASTC/KTX2 procedural dressing | `oakWood`, `treeBark`, `polishedMarble`, `mossyStone`, `brushedGold`, `anodizedCyber`, `neonCircuit`, `frostedCrystal`, `volcanicMagma`, `velvetFabric`, `hologramGlass`, `neonGlow`, `withTint` palette swaps |
| **`VrShapeTemplates`** | Organic & architectural procedural 3D meshes | `rock` (FBM-displaced boulder), `terrainPatch` (5 biomes with slope/elevation splat vertex colors), `neonTube`, `cableArc`, `slashTrail` (`RibbonGeometry`), `extrudedBlade`, `extrudedShield`, `latheColumn`, `latheChalice`, **`text3D`** |
| **`VrMotionKit`** | Zero-GC declarative animation tracks + distance LOD throttling | `VrMotionController`, `VrFloatBobTrack`, `VrSpinTrack`, `VrOrbitTrack`, `VrPulseEmissiveTrack`, `VrFlickerEmissiveTrack`, **`VrHingeJointTrack`** (URDF-style revolute doors/chests/levers), `VrWindSwayTrack` |
| **`VrNatureKit`** | Stylized procedural nature + dense-world pooling | `tree` (`pine`, `oak`, `sakura`, `palm`, `crystal`), `rockCluster`, `brazierTorch`, `campfire`, **`VrDistancePropPool`** (render only the nearest *N* GPU props out of 500+ logical slots) |
| **`VrPropKit`** | Ready-to-use interactive VR props | `treasureChest` (articulated lid hinge), `wallLever`, `hologramPedestal`, `portalArch`, `weaponRack`, `floatingSign3D` |
| **`VrRoomKit`** | Turnkey 1-line 3D VR venues | `sciFiHangar`, `torchDungeon`, `glacialSanctuary`, `grandmasterLibrary`, `zenPavilion`, `minimalistGallery` |

---

## Quick Start

### 1. Bootstrap a complete animated 3D VR room in one call

```dart
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vrlizate_templates/vrlizate_templates.dart';

final scene = Scene();
final room = VrRoomKit.build(
  scene,
  VrRoomPreset.torchDungeon,
  titleSign3D: 'SALA VR',
  dressTexturesAsync: true,
);

// Add custom interactive props using the same motion controller:
final chest = VrPropKit.treasureChest(
  position: vm.Vector3(1.8, 0, -3.2),
  motion: room.motion,
);
room.root.add(chest.root);

// Open the articulated lid when the user selects it with KS31-04 laser / A:
chest.toggle();

// Inside StereoSceneView.onTick(_, dt):
room.tick(dt, viewerPosition: rig.eyeCenter);
```

### 2. Build an open-world terrain with distance-pooled trees

```dart
final terrain = VrShapeTemplates.terrainPatch(
  width: 60,
  depth: 60,
  biome: VrTerrainBiome.alpine,
);
scene.add(terrain);

final forestRoot = Node(name: 'forest');
scene.add(forestRoot);

final pool = VrDistancePropPool<VrTreeStyle>(
  parent: forestRoot,
  maxActive: 40,
  spawnNode: (slot) => VrNatureKit.tree(
    name: slot.id,
    style: slot.data,
    height: 4.5,
    seed: slot.id.hashCode,
    position: slot.position,
    motion: motion,
  ),
);

// Register 400 logical trees — only the 40 closest stay mounted in GPU memory:
for (var i = 0; i < 400; i++) {
  pool.addSlot(VrPooledPropSlot(
    id: 'tree_$i',
    position: vm.Vector3((i % 20 - 10) * 3.5, 0, (i ~/ 20 - 10) * 3.5),
    data: i.isEven ? VrTreeStyle.pine : VrTreeStyle.oak,
  ));
}
pool.update(rig.eyeCenter);
```

### 3. One-line PBR materials & palette swapping

```dart
final gold = VrMaterialKit.brushedGold();
final cyanShieldMat = VrMaterialKit.withTint(
  VrMaterialKit.anodizedCyber().material,
  const Color(0xFF0EA5E9),
);
// Optional asynchronous upgrade to seamless procedural ASTC/KTX2 PBR maps:
await gold.dress(widthMeters: 2.0, heightMeters: 2.0);
```

---

## Architecture & Ecosystem Integration

* Built on **`flutter_scene ^0.25.1`** (right-handed Flutter GPU / Impeller) and **`vrlizate_scene`** (`PbrTextureLibrary`, `VrPbrDefinitions`, `LatheGeometry`, `VrSculptedGeometry`, `VrSky`, `VrLook`).
* Designed for **60–120 Hz mobile VR** (zero per-frame heap allocations in `VrMotionController`, distance-based animation throttling, and GPU prop pooling).
* Compatible with `.vrlz`, `.vrlw`, **LinYuvo KS31-04** Dual-IMU experiences, and standalone Flutter VR apps.

## License

Apache License 2.0 — see [LICENSE](LICENSE).
