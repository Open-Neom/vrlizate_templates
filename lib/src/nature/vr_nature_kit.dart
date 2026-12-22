import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart' hide LatheGeometry;
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vrlizate_scene/vrlizate_scene.dart';

import '../materials/vr_material_kit.dart';
import '../motion/vr_motion_kit.dart';
import '../shapes/vr_shape_templates.dart';

/// Visual archetype for [VrNatureKit.tree].
enum VrTreeStyle {
  pine,
  oak,
  sakura,
  palm,
  crystal,
}

/// Logical entry managed by [VrDistancePropPool].
class VrPooledPropSlot<T> {
  const VrPooledPropSlot({
    required this.id,
    required this.position,
    required this.data,
  });

  final String id;
  final vm.Vector3 position;
  final T data;
}

/// OpenWorldDart-inspired distance-based GPU object pool for dense 3D worlds
/// (forests, boulder fields, lamp rows): register hundreds of logical world
/// coordinates while keeping at most [maxActive] live GPU [Node]s attached to
/// the scene around the viewer.
class VrDistancePropPool<T> {
  VrDistancePropPool({
    required this.parent,
    required this.maxActive,
    required this.spawnNode,
    this.disposeNode,
  }) : assert(maxActive > 0);

  final Node parent;
  final int maxActive;
  final Node Function(VrPooledPropSlot<T> slot) spawnNode;
  final void Function(Node node)? disposeNode;

  final List<VrPooledPropSlot<T>> _slots = <VrPooledPropSlot<T>>[];
  final Map<String, Node> _active = <String, Node>{};
  final List<(int index, double distSq)> _ranked = <(int, double)>[];

  int get totalCount => _slots.length;
  int get activeCount => _active.length;
  Iterable<String> get activeIds => _active.keys;

  void addSlot(VrPooledPropSlot<T> slot) {
    _slots.add(slot);
  }

  void addAll(Iterable<VrPooledPropSlot<T>> slots) {
    _slots.addAll(slots);
  }

  /// Updates which slots are mounted in [parent] so only the [maxActive]
  /// closest entries to [viewerPosition] remain active in the GPU scene graph.
  void update(vm.Vector3 viewerPosition) {
    _ranked.clear();
    for (var i = 0; i < _slots.length; i++) {
      _ranked.add((i, _slots[i].position.distanceToSquared(viewerPosition)));
    }
    _ranked.sort((a, b) => a.$2.compareTo(b.$2));

    final desired = <String>{};
    final limit = math.min(maxActive, _ranked.length);
    for (var i = 0; i < limit; i++) {
      desired.add(_slots[_ranked[i].$1].id);
    }

    // Evict slots that moved outside the nearest window.
    final toRemove = <String>[];
    for (final id in _active.keys) {
      if (!desired.contains(id)) toRemove.add(id);
    }
    for (final id in toRemove) {
      final node = _active.remove(id);
      if (node != null) {
        parent.remove(node);
        disposeNode?.call(node);
      }
    }

    // Spawn newly entering closest slots.
    for (var i = 0; i < limit; i++) {
      final slot = _slots[_ranked[i].$1];
      if (_active.containsKey(slot.id)) continue;
      final node = spawnNode(slot);
      node.localTransform = vm.Matrix4.translationValues(
        slot.position.x,
        slot.position.y,
        slot.position.z,
      );
      parent.add(node);
      _active[slot.id] = node;
    }
  }

  void clear() {
    for (final node in _active.values) {
      parent.remove(node);
      disposeNode?.call(node);
    }
    _active.clear();
    _slots.clear();
  }
}

/// High-level procedural nature templates: stylized multi-part trees with
/// curved trunks and wind sway, organic rock clusters, torch braziers, and
/// flickering campfires.
abstract final class VrNatureKit {
  /// Builds a stylized multi-part 3D tree with curved/tapered trunk and layered
  /// organic canopy (avoiding single flat spheres or cuboids).
  ///
  /// Optionally registers a gentle [VrWindSwayTrack] on [motion].
  static Node tree({
    String name = 'vr_tree',
    VrTreeStyle style = VrTreeStyle.pine,
    double height = 4.2,
    int seed = 11,
    vm.Vector3? position,
    VrMotionController? motion,
  }) {
    final pos = position ?? vm.Vector3.zero();
    final root = Node(name: name)
      ..localTransform = vm.Matrix4.translationValues(pos.x, pos.y, pos.z);
    final rng = math.Random(seed);
    final leanX = (rng.nextDouble() - 0.5) * 0.24;
    final leanZ = (rng.nextDouble() - 0.5) * 0.24;

    final trunkMat = style == VrTreeStyle.crystal
        ? VrMaterialKit.anodizedCyber(
            color: const Color(0xFF1F3B4D),
            accent: const Color(0xFF67E8F9),
          ).material
        : VrMaterialKit.treeBark(seed: seed).material;

    final trunkH = switch (style) {
      VrTreeStyle.pine => height * 0.52,
      VrTreeStyle.palm => height * 0.84,
      VrTreeStyle.crystal => height * 0.45,
      _ => height * 0.58,
    };

    // Curved organic trunk via TubeGeometry + CatmullRomPath.
    final trunkPoints = <vm.Vector3>[
      vm.Vector3(0, 0, 0),
      vm.Vector3(leanX * 0.45, trunkH * 0.35, leanZ * 0.45),
      vm.Vector3(leanX * 1.15, trunkH * 0.72, leanZ * 1.05),
      vm.Vector3(leanX * 0.9, trunkH, leanZ * 0.85),
    ];
    final trunkRadius = style == VrTreeStyle.palm
        ? (height * 0.036).clamp(0.08, 0.22)
        : (height * 0.048).clamp(0.10, 0.28);
    root.add(
      VrShapeTemplates.neonTube(
        name: '${name}_trunk',
        controlPoints: trunkPoints,
        radius: trunkRadius,
        radialSegments: 8,
        stations: 10,
        material: trunkMat,
      ),
    );

    final top = trunkPoints.last;
    switch (style) {
      case VrTreeStyle.pine:
        final foliageMat = VrMaterialKit.pbr(
          const Color(0xFF235D3A),
          roughness: 0.86,
          sheen: const Color(0xFF4ADE80),
        );
        for (var tier = 0; tier < 3; tier++) {
          final frac = tier / 3.0;
          final r = height * (0.34 - frac * 0.09);
          final h = height * (0.28 - frac * 0.03);
          final y = trunkH * 0.55 + tier * height * 0.20;
          final cone = LatheGeometry.revolve([
            vm.Vector2(0.0, 0.0),
            vm.Vector2(r, 0.0),
            vm.Vector2(r * 0.48, h * 0.55),
            vm.Vector2(0.0, h),
          ], segments: 9);
          root.add(
            Node(name: '${name}_pine_$tier', mesh: Mesh(cone, foliageMat))
              ..localTransform = vm.Matrix4.translationValues(
                top.x * (0.6 + frac * 0.4),
                y,
                top.z * (0.6 + frac * 0.4),
              ),
          );
        }

      case VrTreeStyle.oak:
      case VrTreeStyle.sakura:
        final isSakura = style == VrTreeStyle.sakura;
        final leafA = VrMaterialKit.pbr(
          isSakura ? const Color(0xFFF472B6) : const Color(0xFF2F7D43),
          roughness: 0.80,
          sheen: isSakura ? const Color(0xFFFCE7F3) : const Color(0xFF86EFAC),
        );
        final leafB = VrMaterialKit.pbr(
          isSakura ? const Color(0xFFFBCFE8) : const Color(0xFF3E944D),
          roughness: 0.78,
        );
        final offsets = <vm.Vector3>[
          vm.Vector3(0, height * 0.22, 0),
          vm.Vector3(height * 0.19, height * 0.10, height * 0.12),
          vm.Vector3(-height * 0.18, height * 0.12, height * 0.11),
          vm.Vector3(height * 0.06, height * 0.11, -height * 0.20),
          vm.Vector3(-height * 0.12, height * 0.18, -height * 0.12),
        ];
        for (var i = 0; i < offsets.length; i++) {
          final r = height * (i == 0 ? 0.24 : 0.18);
          final puff = VrShapeTemplates.rock(
            name: '${name}_canopy_$i',
            radius: r,
            seed: seed + i * 13,
            jaggedness: 0.18,
            material: i.isEven ? leafA : leafB,
          );
          final p = top + offsets[i];
          puff.localTransform = vm.Matrix4.translationValues(p.x, p.y, p.z);
          root.add(puff);
        }

      case VrTreeStyle.palm:
        final frondMat = VrMaterialKit.pbr(
          const Color(0xFF3F8F3D),
          roughness: 0.72,
          sheen: const Color(0xFFA3E635),
        );
        for (var i = 0; i < 6; i++) {
          final a = (i / 6.0) * math.pi * 2.0;
          final dx = math.cos(a);
          final dz = math.sin(a);
          final frondLen = height * 0.36;
          root.add(
            VrShapeTemplates.slashTrail(
              name: '${name}_frond_$i',
              points: [
                top,
                top + vm.Vector3(dx * frondLen * 0.5, frondLen * 0.26, dz * frondLen * 0.5),
                top + vm.Vector3(dx * frondLen, -frondLen * 0.18, dz * frondLen),
              ],
              width: height * 0.10,
              stations: 8,
              material: frondMat,
            ),
          );
        }

      case VrTreeStyle.crystal:
        final crystalMat = VrMaterialKit.frostedCrystal(
          color: const Color(0xFF38BDF8),
          emissiveStrength: 0.65,
        ).material;
        for (var i = 0; i < 4; i++) {
          final a = (i / 4.0) * math.pi * 2.0 + 0.3;
          final spire = Node(
            name: '${name}_crystal_$i',
            mesh: Mesh(
              VrSculptedGeometry.facetedCrystal(
                radius: height * 0.10,
                height: height * (i == 0 ? 0.55 : 0.38),
                sides: 6,
              ),
              crystalMat,
            ),
          );
          final m = vm.Matrix4.translationValues(
            top.x + math.cos(a) * height * 0.08,
            top.y + height * 0.14,
            top.z + math.sin(a) * height * 0.08,
          );
          if (i > 0) {
            m
              ..rotateY(a)
              ..rotateZ(0.32);
          }
          spire.localTransform = m;
          root.add(spire);
        }
    }

    if (motion != null) {
      motion.add(
        VrWindSwayTrack(
          node: root,
          basePosition: pos,
          maxTiltRadians: style == VrTreeStyle.crystal ? 0.012 : 0.038,
          speed: 1.15 + (seed % 5) * 0.12,
          phase: seed * 0.7,
        ),
      );
    }
    return root;
  }

  /// Multi-boulder natural rock outcrop using [VrShapeTemplates.rock].
  static Node rockCluster({
    String name = 'vr_rock_cluster',
    int count = 4,
    double spread = 1.4,
    double baseRadius = 0.72,
    int seed = 29,
    PhysicallyBasedMaterial? material,
  }) {
    final root = Node(name: name);
    final rng = math.Random(seed);
    final mat = material ?? VrMaterialKit.mossyStone(seed: seed).material;
    for (var i = 0; i < count; i++) {
      final r = baseRadius * (i == 0 ? 1.0 : (0.45 + rng.nextDouble() * 0.45));
      final angle = (i / math.max(1, count - 1)) * math.pi * 2.0 + rng.nextDouble() * 0.5;
      final dist = i == 0 ? 0.0 : spread * (0.45 + rng.nextDouble() * 0.55);
      final rock = VrShapeTemplates.rock(
        name: '${name}_$i',
        radius: r,
        seed: seed + i * 17,
        jaggedness: 0.26,
        material: mat,
      );
      rock.localTransform = vm.Matrix4.translationValues(
        math.cos(angle) * dist,
        r * 0.42,
        math.sin(angle) * dist,
      )..rotateY(rng.nextDouble() * math.pi * 2.0);
      root.add(rock);
    }
    return root;
  }

  /// Sculpted dungeon/temple fire brazier with flickering ember core and
  /// optional dynamic [PointLight].
  static Node brazierTorch({
    String name = 'vr_brazier',
    double height = 1.45,
    Color flameColor = const Color(0xFFFF7A18),
    vm.Vector3? position,
    VrMotionController? motion,
    bool addPointLight = false,
  }) {
    final pos = position ?? vm.Vector3.zero();
    final root = Node(name: name)
      ..localTransform = vm.Matrix4.translationValues(pos.x, pos.y, pos.z);

    final bowlMat = VrMaterialKit.pbr(
      const Color(0xFF332D2C),
      roughness: 0.62,
      metallic: 0.65,
    );
    final bowlGeom = LatheGeometry.revolve([
      vm.Vector2(0.28, 0.0),
      vm.Vector2(0.24, height * 0.12),
      vm.Vector2(0.11, height * 0.25),
      vm.Vector2(0.10, height * 0.72),
      vm.Vector2(0.32, height * 0.86),
      vm.Vector2(0.35, height),
      vm.Vector2(0.28, height),
      vm.Vector2(0.22, height * 0.86),
    ], segments: 12);
    root.add(Node(name: '${name}_stand', mesh: Mesh(bowlGeom, bowlMat)));

    final flameMat = VrMaterialKit.neonGlow(
      color: flameColor,
      strength: 1.65,
    ).material;
    final flame = Node(
      name: '${name}_flame',
      mesh: Mesh(
        VrSculptedGeometry.facetedCrystal(
          radius: 0.18,
          height: 0.42,
          sides: 6,
        ),
        flameMat,
      ),
    )..localTransform = vm.Matrix4.translationValues(0, height + 0.16, 0);
    root.add(flame);

    PointLight? light;
    if (addPointLight) {
      light = PointLight(
        color: vm.Vector3(flameColor.r, flameColor.g, flameColor.b),
        intensity: 3.4,
        range: 9.5,
      );
      root.add(
        Node(name: '${name}_light')
          ..localTransform = vm.Matrix4.translationValues(0, height + 0.35, 0)
          ..addComponent(PointLightComponent(light)),
      );
    }

    if (motion != null) {
      motion.add(
        VrFlickerEmissiveTrack(
          material: flameMat,
          pointLight: light,
          baseLightIntensity: 3.4,
          anchor: pos,
          phase: pos.x * 0.7 + pos.z * 0.4,
        ),
      );
    }
    return root;
  }

  /// Cozy campsite log ring + flickering fire core + stone border.
  static Node campfire({
    String name = 'vr_campfire',
    double radius = 0.65,
    Color flameColor = const Color(0xFFFF6D1F),
    vm.Vector3? position,
    VrMotionController? motion,
    bool addPointLight = false,
  }) {
    final pos = position ?? vm.Vector3.zero();
    final root = Node(name: name)
      ..localTransform = vm.Matrix4.translationValues(pos.x, pos.y, pos.z);
    final stoneMat = VrMaterialKit.mossyStone(seed: 41).material;
    final logMat = VrMaterialKit.treeBark(seed: 17).material;

    for (var i = 0; i < 8; i++) {
      final a = (i / 8.0) * math.pi * 2.0;
      final stone = VrShapeTemplates.rock(
        name: '${name}_stone_$i',
        radius: radius * 0.24,
        seed: 80 + i,
        jaggedness: 0.22,
        material: stoneMat,
      );
      stone.localTransform = vm.Matrix4.translationValues(
        math.cos(a) * radius,
        radius * 0.10,
        math.sin(a) * radius,
      );
      root.add(stone);
    }

    for (var i = 0; i < 3; i++) {
      final a = (i / 3.0) * math.pi;
      final log = Node(
        name: '${name}_log_$i',
        mesh: Mesh(
          CylinderGeometry(
            bottomRadius: radius * 0.11,
            topRadius: radius * 0.11,
            height: radius * 1.25,
          ),
          logMat,
        ),
      );
      log.localTransform = vm.Matrix4.translationValues(0, radius * 0.14, 0)
        ..rotateY(a)
        ..rotateZ(math.pi * 0.44);
      root.add(log);
    }

    final flameMat = VrMaterialKit.neonGlow(
      color: flameColor,
      strength: 1.75,
    ).material;
    root.add(
      Node(
        name: '${name}_embers',
        mesh: Mesh(
          VrSculptedGeometry.facetedCrystal(
            radius: radius * 0.34,
            height: radius * 0.78,
            sides: 6,
          ),
          flameMat,
        ),
      )..localTransform = vm.Matrix4.translationValues(0, radius * 0.38, 0),
    );

    PointLight? light;
    if (addPointLight) {
      light = PointLight(
        color: vm.Vector3(flameColor.r, flameColor.g, flameColor.b),
        intensity: 4.0,
        range: 11.0,
      );
      root.add(
        Node(name: '${name}_light')
          ..localTransform = vm.Matrix4.translationValues(0, radius * 0.7, 0)
          ..addComponent(PointLightComponent(light)),
      );
    }

    if (motion != null) {
      motion.add(
        VrFlickerEmissiveTrack(
          material: flameMat,
          pointLight: light,
          baseLightIntensity: 4.0,
          anchor: pos,
        ),
      );
    }
    return root;
  }
}
