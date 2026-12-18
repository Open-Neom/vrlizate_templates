import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vrlizate_scene/vrlizate_scene.dart';

import '../materials/vr_material_kit.dart';
import '../motion/vr_motion_kit.dart';
import '../shapes/vr_shape_templates.dart';

/// Handle for an articulated 3D treasure chest returned by [VrPropKit.treasureChest].
class VrTreasureChestRig {
  const VrTreasureChestRig({
    required this.root,
    required this.lidHinge,
  });

  final Node root;
  final VrHingeJointTrack lidHinge;

  bool get isOpen => lidHinge.isOpen;
  void open() => lidHinge.open();
  void close() => lidHinge.close();
  void toggle() => lidHinge.toggle();
}

/// Handle for an articulated 3D dungeon/sci-fi wall lever returned by [VrPropKit.wallLever].
class VrWallLeverRig {
  const VrWallLeverRig({
    required this.root,
    required this.leverHinge,
  });

  final Node root;
  final VrHingeJointTrack leverHinge;

  bool get isPulled => leverHinge.isOpen;
  void pull() => leverHinge.open();
  void reset() => leverHinge.close();
  void toggle() => leverHinge.toggle();
}

/// Ready-to-use interactive 3D VR prop templates (articulated treasure chests,
/// wall levers, hologram pedestals, sculpted portal arches, weapon racks, and
/// framed 3D floating signs).
abstract final class VrPropKit {
  /// Builds an oak-and-brass treasure chest with a real URDF-inspired
  /// articulated lid hinge ([VrHingeJointTrack]) and warm golden treasure glow.
  static VrTreasureChestRig treasureChest({
    String name = 'vr_treasure_chest',
    double width = 0.92,
    double height = 0.56,
    double depth = 0.54,
    Color woodColor = const Color(0xFF7B4A2A),
    Color trimColor = const Color(0xFFE6C267),
    vm.Vector3? position,
    VrMotionController? motion,
  }) {
    final pos = position ?? vm.Vector3.zero();
    final root = Node(name: name)
      ..localTransform = vm.Matrix4.translationValues(pos.x, pos.y, pos.z);
    final woodMat = VrMaterialKit.oakWood(color: woodColor).material;
    final brassMat = VrMaterialKit.brushedGold(color: trimColor).material;
    final glowMat = VrMaterialKit.neonGlow(
      color: const Color(0xFFFFD166),
      strength: 1.4,
    ).material;

    final baseH = height * 0.62;
    final lidH = height * 0.38;

    // Chest body.
    root.add(
      Node(
        name: '${name}_body',
        mesh: Mesh(
          VrSculptedGeometry.beveledBox(
            vm.Vector3(width, baseH, depth),
            cornerRadius: 0.04,
            bevelZ: 0.03,
          ),
          woodMat,
        ),
      )..localTransform = vm.Matrix4.translationValues(0, baseH * 0.5, 0),
    );
    // Brass corner bands + front lockplate.
    for (final s in const [-1.0, 1.0]) {
      root.add(
        Node(
          name: '${name}_band_$s',
          mesh: Mesh(
            CuboidGeometry(vm.Vector3(0.06, baseH + 0.01, depth + 0.03)),
            brassMat,
          ),
        )..localTransform = vm.Matrix4.translationValues(
            s * width * 0.36,
            baseH * 0.5,
            0,
          ),
      );
    }
    root.add(
      Node(
        name: '${name}_lock',
        mesh: Mesh(CuboidGeometry(vm.Vector3(0.14, 0.16, 0.05)), brassMat),
      )..localTransform = vm.Matrix4.translationValues(
          0,
          baseH * 0.85,
          depth * 0.5 + 0.015,
        ),
    );
    // Glowing golden treasure mound inside.
    root.add(
      Node(
        name: '${name}_loot_glow',
        mesh: Mesh(
          CuboidGeometry(vm.Vector3(width * 0.78, 0.08, depth * 0.72)),
          glowMat,
        ),
      )..localTransform = vm.Matrix4.translationValues(0, baseH - 0.03, 0),
    );

    // Articulated lid pivoting around the rear-top edge (-depth/2, baseH).
    final lidPivot = Node(name: '${name}_lid_pivot');
    final lidMesh = Node(
      name: '${name}_lid',
      mesh: Mesh(
        VrSculptedGeometry.beveledBox(
          vm.Vector3(width + 0.02, lidH, depth + 0.02),
          cornerRadius: 0.06,
          bevelZ: 0.05,
        ),
        woodMat,
      ),
    )..localTransform = vm.Matrix4.translationValues(0, lidH * 0.5, depth * 0.5);
    lidPivot.add(lidMesh);
    root.add(lidPivot);

    final hinge = VrHingeJointTrack(
      pivotNode: lidPivot,
      pivotPosition: vm.Vector3(0, baseH, -depth * 0.5),
      hingeAxis: vm.Vector3(-1, 0, 0),
      minDegrees: 0.0,
      maxDegrees: 95.0,
    );
    motion?.add(hinge);
    return VrTreasureChestRig(root: root, lidHinge: hinge);
  }

  /// Builds an articulated dungeon/sci-fi lever with base plate, pivoting arm,
  /// and glowing pull handle.
  static VrWallLeverRig wallLever({
    String name = 'vr_wall_lever',
    Color handleColor = const Color(0xFFEF4444),
    vm.Vector3? position,
    VrMotionController? motion,
  }) {
    final pos = position ?? vm.Vector3.zero();
    final root = Node(name: name)
      ..localTransform = vm.Matrix4.translationValues(pos.x, pos.y, pos.z);
    final metalMat = VrMaterialKit.anodizedCyber().material;
    final knobMat = VrMaterialKit.neonGlow(
      color: handleColor,
      strength: 1.3,
    ).material;

    root.add(
      Node(
        name: '${name}_plate',
        mesh: Mesh(
          VrSculptedGeometry.beveledBox(vm.Vector3(0.28, 0.42, 0.08)),
          metalMat,
        ),
      ),
    );
    final pivot = Node(name: '${name}_pivot');
    pivot.add(
      Node(
        name: '${name}_shaft',
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 0.024, topRadius: 0.024, height: 0.44),
          metalMat,
        ),
      )..localTransform = vm.Matrix4.translationValues(0, 0.22, 0.04),
    );
    pivot.add(
      Node(
        name: '${name}_knob',
        mesh: Mesh(SphereGeometry(radius: 0.068), knobMat),
      )..localTransform = vm.Matrix4.translationValues(0, 0.44, 0.04),
    );
    root.add(pivot);

    final hinge = VrHingeJointTrack(
      pivotNode: pivot,
      pivotPosition: vm.Vector3(0, 0, 0.04),
      hingeAxis: vm.Vector3(1, 0, 0),
      minDegrees: -32.0,
      maxDegrees: 52.0,
      initialDegrees: -32.0,
    );
    motion?.add(hinge);
    return VrWallLeverRig(root: root, leverHinge: hinge);
  }

  /// Sculpted fluted/sci-fi exhibition pedestal topped with a floating rotating
  /// faceted crystal and pulsing neon energy halo.
  static Node hologramPedestal({
    String name = 'vr_holo_pedestal',
    double height = 1.15,
    Color accent = const Color(0xFF00E5FF),
    vm.Vector3? position,
    VrMotionController? motion,
  }) {
    final pos = position ?? vm.Vector3.zero();
    final root = Node(name: name)
      ..localTransform = vm.Matrix4.translationValues(pos.x, pos.y, pos.z);

    final baseMat = VrMaterialKit.anodizedCyber(accent: accent).material;
    final haloMat = VrMaterialKit.neonGlow(color: accent, strength: 1.45).material;
    final crystalMat = VrMaterialKit.frostedCrystal(
      color: accent,
      emissiveStrength: 0.75,
    ).material;

    root.add(
      Node(
        name: '${name}_base',
        mesh: Mesh(
          VrSculptedGeometry.flutedPedestal(
            bottomRadius: 0.34,
            topRadius: 0.28,
            height: height,
            centerAtOrigin: false,
          ),
          baseMat,
        ),
      ),
    );
    root.add(
      Node(
        name: '${name}_halo',
        mesh: Mesh(TorusGeometry(radius: 0.36, tubeRadius: 0.025), haloMat),
      )..localTransform = vm.Matrix4.translationValues(0, height + 0.04, 0)
        ..localTransform.rotateX(math.pi * 0.5),
    );

    final crystalPos = vm.Vector3(0, height + 0.48, 0);
    final crystal = Node(
      name: '${name}_crystal',
      mesh: Mesh(
        VrSculptedGeometry.facetedCrystal(
          radius: 0.19,
          height: 0.52,
          sides: 6,
        ),
        crystalMat,
      ),
    )..localTransform = vm.Matrix4.translationValues(
        crystalPos.x,
        crystalPos.y,
        crystalPos.z,
      );
    root.add(crystal);

    if (motion != null) {
      motion.add(
        VrFloatBobTrack(
          node: crystal,
          basePosition: crystalPos,
          amplitude: 0.08,
          speed: 1.8,
          spinSpeed: 0.85,
        ),
      );
      motion.add(
        VrPulseEmissiveTrack(
          material: haloMat,
          speed: 2.2,
          amplitude: 0.28,
          anchor: pos,
        ),
      );
    }
    return root;
  }

  /// Sculpted VR portal gateway with twin pillars, curved `TubeGeometry` arch,
  /// and translucent pulsing portal core.
  static Node portalArch({
    String name = 'vr_portal_arch',
    double width = 2.6,
    double height = 3.2,
    Color accent = const Color(0xFF38BDF8),
    vm.Vector3? position,
    VrMotionController? motion,
  }) {
    final pos = position ?? vm.Vector3.zero();
    final root = Node(name: name)
      ..localTransform = vm.Matrix4.translationValues(pos.x, pos.y, pos.z);

    final frameMat = VrMaterialKit.anodizedCyber(accent: accent).material;
    final neonMat = VrMaterialKit.neonGlow(color: accent, strength: 1.55).material;
    final veilMat = VrMaterialKit.hologramGlass(
      color: accent,
      alpha: 0.32,
      emissiveStrength: 1.15,
    ).material;

    final hw = width * 0.5;
    final archPoints = <vm.Vector3>[
      vm.Vector3(-hw, 0, 0),
      vm.Vector3(-hw, height * 0.68, 0),
      vm.Vector3(-hw * 0.65, height * 0.94, 0),
      vm.Vector3(0, height, 0),
      vm.Vector3(hw * 0.65, height * 0.94, 0),
      vm.Vector3(hw, height * 0.68, 0),
      vm.Vector3(hw, 0, 0),
    ];
    root.add(
      VrShapeTemplates.neonTube(
        name: '${name}_frame',
        controlPoints: archPoints,
        radius: 0.16,
        radialSegments: 10,
        stations: 28,
        material: frameMat,
      ),
    );
    root.add(
      VrShapeTemplates.neonTube(
        name: '${name}_glow_rim',
        controlPoints: [
          for (final p in archPoints) vm.Vector3(p.x * 0.92, p.y * 0.96, 0.08),
        ],
        radius: 0.045,
        radialSegments: 8,
        stations: 28,
        material: neonMat,
      ),
    );
    root.add(
      Node(
        name: '${name}_veil',
        mesh: Mesh(
          DiscGeometry(radius: math.min(hw * 0.88, height * 0.45)),
          veilMat,
        ),
      )..localTransform = vm.Matrix4.translationValues(0, height * 0.48, 0),
    );

    if (motion != null) {
      motion.add(
        VrPulseEmissiveTrack(
          material: neonMat,
          speed: 2.0,
          amplitude: 0.25,
          anchor: pos,
        ),
      );
      motion.add(
        VrPulseEmissiveTrack(
          material: veilMat,
          speed: 1.4,
          amplitude: 0.30,
          phase: 1.0,
          anchor: pos,
        ),
      );
    }
    return root;
  }

  /// Display rack pairing an extruded hero blade and heraldic shield.
  static Node weaponRack({
    String name = 'vr_weapon_rack',
    Color accent = const Color(0xFFE6C267),
    vm.Vector3? position,
  }) {
    final pos = position ?? vm.Vector3.zero();
    final root = Node(name: name)
      ..localTransform = vm.Matrix4.translationValues(pos.x, pos.y, pos.z);
    final oak = VrMaterialKit.oakWood().material;
    final gold = VrMaterialKit.brushedGold(color: accent).material;

    root.add(
      Node(
        name: '${name}_stand',
        mesh: Mesh(
          VrSculptedGeometry.beveledBox(vm.Vector3(1.1, 0.14, 0.44)),
          oak,
        ),
      )..localTransform = vm.Matrix4.translationValues(0, 0.07, 0),
    );
    final blade = VrShapeTemplates.extrudedBlade(name: '${name}_blade')
      ..localTransform = vm.Matrix4.translationValues(-0.26, 0.34, 0)
        ..localTransform.rotateZ(-0.18);
    root.add(blade);
    root.add(
      Node(
        name: '${name}_crossguard',
        mesh: Mesh(CuboidGeometry(vm.Vector3(0.28, 0.04, 0.06)), gold),
      )..localTransform = vm.Matrix4.translationValues(-0.26, 0.34, 0)
        ..localTransform.rotateZ(-0.18),
    );
    final shield = VrShapeTemplates.extrudedShield(name: '${name}_shield')
      ..localTransform = vm.Matrix4.translationValues(0.28, 0.62, 0.04)
        ..localTransform.rotateY(-0.24);
    root.add(shield);
    return root;
  }

  /// Framed 3D extruded typography marquee floating at [position].
  static Node floatingSign3D(
    String text, {
    String name = 'vr_floating_sign_3d',
    double letterHeight = 0.28,
    Color accent = const Color(0xFF00E5FF),
    vm.Vector3? position,
    VrMotionController? motion,
  }) {
    final pos = position ?? vm.Vector3.zero();
    final root = Node(name: name)
      ..localTransform = vm.Matrix4.translationValues(pos.x, pos.y, pos.z);
    final textMat = VrMaterialKit.neonGlow(color: accent, strength: 1.4).material;
    final backMat = VrMaterialKit.anodizedCyber().material;

    final estWidth = math.max(1.2, text.length * (letterHeight * 0.72) + 0.55);
    root.add(
      Node(
        name: '${name}_backing',
        mesh: Mesh(
          VrSculptedGeometry.beveledBox(
            vm.Vector3(estWidth, letterHeight * 1.9, 0.08),
            cornerRadius: 0.06,
          ),
          backMat,
        ),
      )..localTransform = vm.Matrix4.translationValues(0, 0, -0.08),
    );
    root.add(
      VrShapeTemplates.text3D(
        text,
        name: '${name}_letters',
        letterHeight: letterHeight,
        depth: 0.07,
        material: textMat,
      ),
    );

    if (motion != null) {
      motion.add(
        VrFloatBobTrack(
          node: root,
          basePosition: pos,
          amplitude: 0.05,
          speed: 1.3,
        ),
      );
    }
    return root;
  }
}
