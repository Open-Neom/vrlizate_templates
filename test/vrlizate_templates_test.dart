import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart' hide LatheGeometry;
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vrlizate_scene/vrlizate_scene.dart';
import 'package:vrlizate_templates/vrlizate_templates.dart';

void main() {
  group('VrMaterialKit', () {
    test('provides tuned PBR presets and procedural PbrTextureRequest hooks', () {
      final presets = [
        VrMaterialKit.oakWood(),
        VrMaterialKit.treeBark(),
        VrMaterialKit.polishedMarble(),
        VrMaterialKit.mossyStone(),
        VrMaterialKit.brushedGold(),
        VrMaterialKit.anodizedCyber(),
        VrMaterialKit.neonCircuit(),
        VrMaterialKit.frostedCrystal(),
        VrMaterialKit.volcanicMagma(),
        VrMaterialKit.velvetFabric(),
        VrMaterialKit.hologramGlass(),
        VrMaterialKit.neonGlow(),
      ];
      expect(presets.map((p) => p.name).toSet(), hasLength(presets.length));
      expect(VrMaterialKit.brushedGold().material.metallicFactor, greaterThan(0.9));
      expect(VrMaterialKit.frostedCrystal().material.clearcoat, greaterThan(0.8));
      expect(VrMaterialKit.frostedCrystal().textureRequest?.surface, PbrSurface.voronoiCrystal);
      expect(VrMaterialKit.volcanicMagma().textureRequest?.surface, PbrSurface.magmaCracks);
      expect(VrMaterialKit.mossyStone().textureRequest?.surface, PbrSurface.mossyCobble);
      expect(VrMaterialKit.treeBark().textureRequest?.surface, PbrSurface.treeBark);
      expect(VrMaterialKit.neonCircuit().textureRequest?.surface, PbrSurface.circuitNeon);
    });

    test('withTint clones PBR parameters with swapped color without mutating source', () {
      final base = VrMaterialKit.anodizedCyber().material;
      final tinted = VrMaterialKit.withTint(base, const Color(0xFFFF3366));
      expect(tinted.metallicFactor, closeTo(base.metallicFactor, 1e-6));
      expect(tinted.clearcoat, closeTo(base.clearcoat, 1e-6));
      expect(tinted.baseColorFactor.r, greaterThan(0.9));
      expect(base.baseColorFactor.r, lessThan(0.3));
    });
  });

  group('VrShapeTemplates', () {
    test('rockArrays produces non-degenerate organic meshes with unit normals', () {
      final a = VrShapeTemplates.rockArrays(radius: 1.0, seed: 11);
      final b = VrShapeTemplates.rockArrays(radius: 1.0, seed: 11);
      expect(a.vertexCount, greaterThan(100));
      expect(a.triangleCount, greaterThan(180));
      expect(a.positions, orderedEquals(b.positions));
      for (var i = 0; i < a.normals.length; i += 3) {
        final len = vm.Vector3(a.normals[i], a.normals[i + 1], a.normals[i + 2]).length;
        expect(len, closeTo(1.0, 1e-3));
      }
    });

    test('terrainPatchArrays builds smooth heightmap with biome vertex colors', () {
      for (final biome in VrTerrainBiome.values) {
        final t = VrShapeTemplates.terrainPatchArrays(
          width: 20,
          depth: 20,
          segmentsX: 12,
          segmentsZ: 12,
          biome: biome,
        );
        expect(t.vertexCount, 13 * 13);
        expect(t.triangleCount, 12 * 12 * 2);
        expect(t.colors, isNotNull);
        expect(t.colors!.length, t.vertexCount * 4);
      }
    });

    test('CPU path sampling, extruded contours, lathe profiles, and 3D text metrics are valid', () {
      final path = CatmullRomPath([
        vm.Vector3(0, 0, 0),
        vm.Vector3(1, 1, 0),
        vm.Vector3(2, 0, 0),
      ]);
      expect(path.length, greaterThan(2.0));
      final blade = VrShapeTemplates.bladeProfile();
      final shield = VrShapeTemplates.shieldProfile();
      final lathe = LatheGeometry.revolveArrays([
        vm.Vector2(0.3, 0.0),
        vm.Vector2(0.2, 1.0),
        vm.Vector2(0.0, 1.2),
      ], segments: 12);
      expect(blade, hasLength(5));
      expect(shield, hasLength(5));
      expect(lathe.positions.length, greaterThan(60));
      expect(VrShapeTemplates.text3DSegmentCount('VRLIZATE 3D!'), greaterThan(20));
    });

    test(
      'GPU swept, extruded, lathe, and 3D text templates build valid Nodes',
      () {
        final tube = VrShapeTemplates.neonTube(
          controlPoints: [vm.Vector3(0, 0, 0), vm.Vector3(1, 1, 0), vm.Vector3(2, 0, 0)],
        );
        final cable = VrShapeTemplates.cableArc(
          from: vm.Vector3(-2, 3, 0),
          to: vm.Vector3(2, 3, 0),
        );
        final trail = VrShapeTemplates.slashTrail(
          points: [vm.Vector3(0, 1, 0), vm.Vector3(0.5, 1.3, -0.3), vm.Vector3(1, 1, 0)],
        );
        final blade = VrShapeTemplates.extrudedBlade();
        final shield = VrShapeTemplates.extrudedShield();
        final column = VrShapeTemplates.latheColumn();
        final chalice = VrShapeTemplates.latheChalice();
        final sign = VrShapeTemplates.text3D('VRLIZATE 3D!');

        expect(tube.name, 'vr_neon_tube');
        expect(cable.name, 'vr_cable_arc');
        expect(trail.name, 'vr_slash_trail');
        expect(blade.name, 'vr_blade');
        expect(shield.name, 'vr_shield');
        expect(column.name, 'vr_column');
        expect(chalice.name, 'vr_chalice');
        expect(sign.children.length, greaterThan(20));
      },
      skip: !const bool.fromEnvironment('VRLIZATE_SCENE_GPU_TEST'),
    );
  });

  group('VrMotionKit', () {
    test('VrHingeJointTrack smoothly converges between min/max angle limits', () {
      final motion = VrMotionController();
      final pivot = Node(name: 'door_pivot');
      final hinge = motion.add(
        VrHingeJointTrack(
          pivotNode: pivot,
          pivotPosition: vm.Vector3(0, 1, 0),
          minDegrees: 0,
          maxDegrees: 95,
        ),
      );
      expect(hinge.isOpen, isFalse);
      hinge.open();
      expect(hinge.isOpen, isTrue);
      for (var i = 0; i < 60; i++) {
        motion.tick(1 / 60);
      }
      expect(hinge.currentDegrees, closeTo(95.0, 0.5));
      hinge.toggle();
      expect(hinge.isOpen, isFalse);
      for (var i = 0; i < 60; i++) {
        motion.tick(1 / 60);
      }
      expect(hinge.currentDegrees, closeTo(0.0, 0.5));
    });

    test('VrFloatBobTrack, VrSpinTrack, VrOrbitTrack, VrPulseEmissiveTrack, VrFlickerEmissiveTrack, and VrWindSwayTrack advance smoothly', () {
      final motion = VrMotionController();
      final a = Node(name: 'float');
      final b = Node(name: 'spin');
      final c = Node(name: 'orbit');
      final d = Node(name: 'sway');
      final glowMat = VrMaterialKit.neonGlow().material;
      final fireMat = VrMaterialKit.neonGlow(color: const Color(0xFFFF7A18)).material;

      motion.add(VrFloatBobTrack(node: a, basePosition: vm.Vector3(0, 1, 0), amplitude: 0.25, spinSpeed: 1.0));
      motion.add(VrSpinTrack(node: b, position: vm.Vector3(1, 0, 0)));
      motion.add(VrOrbitTrack(node: c, center: vm.Vector3.zero(), radiusX: 2.0));
      motion.add(VrWindSwayTrack(node: d, basePosition: vm.Vector3(0, 0, -2)));
      motion.add(VrPulseEmissiveTrack(material: glowMat));
      motion.add(VrFlickerEmissiveTrack(material: fireMat));

      expect(motion.trackCount, 6);
      for (var i = 0; i < 20; i++) {
        motion.tick(1 / 60);
      }
      expect(a.localTransform.getTranslation().y, isNot(closeTo(1.0, 1e-4)));
      expect(c.localTransform.getTranslation().length, closeTo(2.0, 0.05));
    });

    test('distance throttling skips far frames while keeping near tracks at full rate', () {
      final motion = VrMotionController(nearFullRateMeters: 5.0, midHalfRateMeters: 12.0);
      final near = _CountingTrack(vm.Vector3(0, 0, -2));
      final far = _CountingTrack(vm.Vector3(0, 0, -30));
      motion.add(near);
      motion.add(far);

      final viewer = vm.Vector3.zero();
      for (var i = 0; i < 40; i++) {
        motion.tick(1 / 60, viewerPosition: viewer);
      }
      expect(near.calls, 40);
      expect(far.calls, 10);
    });
  });

  group('VrNatureKit, VrPropKit & VrRoomKit', () {
    test('VrDistancePropPool mounts only maxActive nearest props out of 100 slots', () {
      final parent = Node(name: 'forest');
      final pool = VrDistancePropPool<int>(
        parent: parent,
        maxActive: 8,
        spawnNode: (slot) => Node(name: slot.id),
      );
      for (var i = 0; i < 100; i++) {
        pool.addSlot(
          VrPooledPropSlot(
            id: 'tree_$i',
            position: vm.Vector3(i * 2.0, 0, 0),
            data: i,
          ),
        );
      }
      pool.update(vm.Vector3(0, 0, 0));
      expect(pool.activeCount, 8);
      expect(pool.activeIds, contains('tree_0'));
      expect(pool.activeIds, isNot(contains('tree_99')));

      // Walk to far end -> pool swaps active window seamlessly.
      pool.update(vm.Vector3(198, 0, 0));
      expect(pool.activeCount, 8);
      expect(pool.activeIds, contains('tree_99'));
      expect(pool.activeIds, isNot(contains('tree_0')));
    });

    test('VrRoomKit exposes 6 distinct turnkey room preset specs', () {
      final specs = VrRoomPreset.values.map(VrRoomKit.describe).toList();
      expect(specs, hasLength(6));
      expect(specs.map((s) => s.title).toSet(), hasLength(6));
      expect(specs.map((s) => s.accentColor).toSet(), hasLength(6));
      expect(specs.every((s) => s.look.bloomThreshold >= 1.2), isTrue);
    });

    test(
      'GPU: all 5 tree styles, torches, campfire, and articulated props build cleanly',
      () {
        final motion = VrMotionController();
        for (final style in VrTreeStyle.values) {
          final t = VrNatureKit.tree(style: style, motion: motion);
          expect(t.children, isNotEmpty);
        }
        expect(VrNatureKit.rockCluster().children, hasLength(4));
        expect(VrNatureKit.brazierTorch(motion: motion, addPointLight: true).children, isNotEmpty);
        expect(VrNatureKit.campfire(motion: motion).children, isNotEmpty);

        final chest = VrPropKit.treasureChest(motion: motion);
        chest.open();
        final lever = VrPropKit.wallLever(motion: motion);
        lever.pull();
        expect(VrPropKit.hologramPedestal(motion: motion).children, isNotEmpty);
        expect(VrPropKit.portalArch(motion: motion).children, isNotEmpty);
        expect(VrPropKit.weaponRack().children, isNotEmpty);
        expect(VrPropKit.floatingSign3D('HOLA VR', motion: motion).children, isNotEmpty);

        motion.tick(1 / 60, viewerPosition: vm.Vector3.zero());
        expect(chest.lidHinge.currentDegrees, greaterThan(0));
        expect(lever.leverHinge.currentDegrees, greaterThan(-32));
      },
      skip: !const bool.fromEnvironment('VRLIZATE_SCENE_GPU_TEST'),
    );

    test(
      'GPU: all 6 VrRoomKit turnkey presets assemble and animate cleanly',
      () {
        for (final preset in VrRoomPreset.values) {
          final scene = Scene();
          final room = VrRoomKit.build(
            scene,
            preset,
            titleSign3D: preset.name,
          );
          expect(room.root.children.length, greaterThan(5));
          expect(room.materialPresets, isNotEmpty);
          room.tick(1 / 60, viewerPosition: room.spawnPosition);
          scene.dispose();
        }
      },
      skip: !const bool.fromEnvironment('VRLIZATE_SCENE_GPU_TEST'),
    );
  });
}

class _CountingTrack extends VrMotionTrack {
  _CountingTrack(this._anchor);
  final vm.Vector3 _anchor;
  int calls = 0;

  @override
  vm.Vector3 get anchorPosition => _anchor;

  @override
  void apply(double elapsedSeconds, double dt) {
    calls++;
  }
}
