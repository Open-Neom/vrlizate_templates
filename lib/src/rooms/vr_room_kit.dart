import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vrlizate_scene/vrlizate_scene.dart';

import '../materials/vr_material_kit.dart';
import '../motion/vr_motion_kit.dart';
import '../nature/vr_nature_kit.dart';
import '../props/vr_prop_kit.dart';
import '../shapes/vr_shape_templates.dart';

/// Turnkey 3D architectural room presets for instant VR experience scaffolding.
enum VrRoomPreset {
  sciFiHangar,
  torchDungeon,
  glacialSanctuary,
  grandmasterLibrary,
  zenPavilion,
  minimalistGallery,
}

/// Complete ready-to-render 3D VR room bundle returned by [VrRoomKit.build].
class VrRoomAssembly {
  const VrRoomAssembly({
    required this.preset,
    required this.root,
    required this.look,
    required this.motion,
    required this.spawnPosition,
    required this.materialPresets,
  });

  final VrRoomPreset preset;
  final Node root;
  final VrLook look;
  final VrMotionController motion;
  final vm.Vector3 spawnPosition;
  final List<VrMaterialPreset> materialPresets;

  /// Advances all built-in room animations (torches, floating crystals, wind
  /// sway, pulsing arches) with optional distance LOD throttling.
  void tick(double dt, {vm.Vector3? viewerPosition}) {
    motion.tick(dt, viewerPosition: viewerPosition);
  }

  /// Asynchronously upgrades all room materials to procedural ASTC/KTX2 PBR
  /// maps once the GPU context is ready.
  void dressPbrTextures({VrQualityTier? qualityTier}) {
    VrMaterialKit.dressAllAsync(materialPresets, qualityTier: qualityTier);
  }
}

/// Headless metadata summary for one [VrRoomPreset].
class VrRoomPresetSpec {
  const VrRoomPresetSpec({
    required this.preset,
    required this.title,
    required this.accentColor,
    required this.look,
  });

  final VrRoomPreset preset;
  final String title;
  final Color accentColor;
  final VrLook look;
}

/// One-line turnkey 3D VR venue builder so Flutter developers can bootstrap a
/// rich, atmospheric, animated VR space in a single call and drop in their own
/// interactive gameplay or UI.
abstract final class VrRoomKit {
  /// Returns headless visual metadata for [preset] without touching GPU state.
  static VrRoomPresetSpec describe(VrRoomPreset preset) => switch (preset) {
    VrRoomPreset.sciFiHangar => const VrRoomPresetSpec(
      preset: VrRoomPreset.sciFiHangar,
      title: 'Hangar Sci-Fi',
      accentColor: Color(0xFF00E5FF),
      look: VrLook(exposure: 1.02, bloomIntensity: 0.24, bloomThreshold: 1.2),
    ),
    VrRoomPreset.torchDungeon => const VrRoomPresetSpec(
      preset: VrRoomPreset.torchDungeon,
      title: 'Cripta de Antorchas',
      accentColor: Color(0xFFFF7A18),
      look: VrLook(exposure: 1.04, bloomIntensity: 0.22, bloomThreshold: 1.2),
    ),
    VrRoomPreset.glacialSanctuary => const VrRoomPresetSpec(
      preset: VrRoomPreset.glacialSanctuary,
      title: 'Santuario Glacial',
      accentColor: Color(0xFF67E8F9),
      look: VrLook(exposure: 1.05, bloomIntensity: 0.20, bloomThreshold: 1.28),
    ),
    VrRoomPreset.grandmasterLibrary => const VrRoomPresetSpec(
      preset: VrRoomPreset.grandmasterLibrary,
      title: 'Salón Gran Maestro',
      accentColor: Color(0xFFE6C267),
      look: VrLook(exposure: 1.04, bloomIntensity: 0.14, bloomThreshold: 1.4),
    ),
    VrRoomPreset.zenPavilion => const VrRoomPresetSpec(
      preset: VrRoomPreset.zenPavilion,
      title: 'Pabellón Zen',
      accentColor: Color(0xFF5EEAD4),
      look: VrLook(exposure: 1.04, bloomIntensity: 0.15, bloomThreshold: 1.38),
    ),
    VrRoomPreset.minimalistGallery => const VrRoomPresetSpec(
      preset: VrRoomPreset.minimalistGallery,
      title: 'Galería Minimalista',
      accentColor: Color(0xFF60A5FA),
      look: VrLook(exposure: 1.05, bloomIntensity: 0.16, bloomThreshold: 1.35),
    ),
  };

  static VrRoomAssembly build(
    Scene scene,
    VrRoomPreset preset, {
    double width = 14.0,
    double depth = 16.0,
    double height = 5.4,
    String? titleSign3D,
    bool dressTexturesAsync = false,
  }) {
    final motion = VrMotionController();
    final root = Node(name: 'vr_room_${preset.name}');
    final presets = <VrMaterialPreset>[];
    final hw = width * 0.5;
    final hd = depth * 0.5;

    final (sky, ibl, look, lightColor) = switch (preset) {
      VrRoomPreset.sciFiHangar => (
        VrSky.interior(
          ceiling: vm.Vector3(0.02, 0.05, 0.14),
          walls: vm.Vector3(0.05, 0.12, 0.24),
          floor: vm.Vector3(0.02, 0.04, 0.08),
        ),
        1.05,
        const VrLook(exposure: 1.02, bloomIntensity: 0.24, bloomThreshold: 1.2),
        vm.Vector3(0.82, 0.94, 1.0),
      ),
      VrRoomPreset.torchDungeon => (
        VrSky.interior(
          ceiling: vm.Vector3(0.07, 0.04, 0.04),
          walls: vm.Vector3(0.16, 0.10, 0.08),
          floor: vm.Vector3(0.06, 0.04, 0.04),
        ),
        1.02,
        const VrLook(exposure: 1.04, bloomIntensity: 0.22, bloomThreshold: 1.2),
        vm.Vector3(1.0, 0.84, 0.68),
      ),
      VrRoomPreset.glacialSanctuary => (
        VrSky.interior(
          ceiling: vm.Vector3(0.05, 0.16, 0.26),
          walls: vm.Vector3(0.12, 0.28, 0.38),
          floor: vm.Vector3(0.09, 0.18, 0.24),
        ),
        1.14,
        const VrLook(exposure: 1.05, bloomIntensity: 0.20, bloomThreshold: 1.28),
        vm.Vector3(0.84, 0.96, 1.0),
      ),
      VrRoomPreset.grandmasterLibrary => (
        VrSky.interior(
          ceiling: vm.Vector3(0.15, 0.10, 0.06),
          walls: vm.Vector3(0.26, 0.19, 0.12),
          floor: vm.Vector3(0.10, 0.07, 0.04),
        ),
        1.12,
        const VrLook(exposure: 1.04, bloomIntensity: 0.14, bloomThreshold: 1.4),
        vm.Vector3(1.0, 0.92, 0.78),
      ),
      VrRoomPreset.zenPavilion => (
        VrSky.interior(
          ceiling: vm.Vector3(0.10, 0.12, 0.10),
          walls: vm.Vector3(0.22, 0.19, 0.15),
          floor: vm.Vector3(0.12, 0.10, 0.08),
        ),
        1.12,
        const VrLook(exposure: 1.04, bloomIntensity: 0.15, bloomThreshold: 1.38),
        vm.Vector3(1.0, 0.94, 0.84),
      ),
      VrRoomPreset.minimalistGallery => (
        VrSky.interior(
          ceiling: vm.Vector3(0.08, 0.12, 0.22),
          walls: vm.Vector3(0.14, 0.19, 0.30),
          floor: vm.Vector3(0.09, 0.12, 0.18),
        ),
        1.15,
        const VrLook(exposure: 1.05, bloomIntensity: 0.16, bloomThreshold: 1.35),
        vm.Vector3(0.95, 0.97, 1.0),
      ),
    };

    VrSky.applyGradient(scene, sky, intensity: ibl);

    // Key directional light.
    root.add(
      Node(name: 'room_key_light')
        ..localTransform = vm.Matrix4.compose(
          vm.Vector3(0, height + 1.5, 2.0),
          vm.Quaternion.euler(0.20, -0.62, 0.0),
          vm.Vector3.all(1.0),
        )
        ..addComponent(
          DirectionalLightComponent(
            DirectionalLight(color: lightColor, intensity: 2.6),
          ),
        ),
    );

    // Select floor & wall presets per room archetype.
    final (floorPreset, wallPreset, accentColor) = switch (preset) {
      VrRoomPreset.sciFiHangar => (
        VrMaterialKit.anodizedCyber(),
        VrMaterialKit.neonCircuit(),
        const Color(0xFF00E5FF),
      ),
      VrRoomPreset.torchDungeon => (
        VrMaterialKit.mossyStone(),
        VrMaterialKit.mossyStone(stoneColor: const Color(0xFF4B505A), seed: 59),
        const Color(0xFFFF7A18),
      ),
      VrRoomPreset.glacialSanctuary => (
        VrMaterialKit.polishedMarble(
          color: const Color(0xFFD6EEF8),
          veinColor: const Color(0xFF5FA8C8),
        ),
        VrMaterialKit.frostedCrystal(alpha: 1.0, emissiveStrength: 0.12),
        const Color(0xFF67E8F9),
      ),
      VrRoomPreset.grandmasterLibrary => (
        VrMaterialKit.oakWood(color: const Color(0xFF6E4326)),
        VrMaterialKit.polishedMarble(color: const Color(0xFFE9DFD0)),
        const Color(0xFFE6C267),
      ),
      VrRoomPreset.zenPavilion => (
        VrMaterialKit.oakWood(color: const Color(0xFF8C623D)),
        VrMaterialKit.velvetFabric(color: const Color(0xFF28594E)),
        const Color(0xFF5EEAD4),
      ),
      VrRoomPreset.minimalistGallery => (
        VrMaterialKit.polishedMarble(color: const Color(0xFFD5DCE8)),
        VrMaterialKit.anodizedCyber(color: const Color(0xFF22314A)),
        const Color(0xFF60A5FA),
      ),
    };
    presets.addAll([floorPreset, wallPreset]);

    // Floor & perimeter enclosure.
    root.add(
      Node(
        name: 'room_floor',
        mesh: Mesh(CuboidGeometry(vm.Vector3(width, 0.2, depth)), floorPreset.material),
      )..localTransform = vm.Matrix4.translationValues(0, -0.1, 0),
    );
    for (final side in const [-1.0, 1.0]) {
      root.add(
        Node(
          name: 'room_wall_${side < 0 ? "l" : "r"}',
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.24, height, depth)), wallPreset.material),
        )..localTransform = vm.Matrix4.translationValues(side * hw, height * 0.5, 0),
      );
      root.add(
        Node(
          name: 'room_wall_${side < 0 ? "back" : "front"}',
          mesh: Mesh(CuboidGeometry(vm.Vector3(width, height, 0.24)), wallPreset.material),
        )..localTransform = vm.Matrix4.translationValues(0, height * 0.5, side * hd),
      );
    }

    // Bespoke architectural signature props per preset.
    switch (preset) {
      case VrRoomPreset.sciFiHangar:
        root.add(
          VrPropKit.portalArch(
            accent: accentColor,
            position: vm.Vector3(0, 0, -hd + 1.8),
            motion: motion,
          ),
        );
        for (final side in const [-1.0, 1.0]) {
          root.add(
            VrPropKit.hologramPedestal(
              name: 'hangar_pedestal_$side',
              accent: accentColor,
              position: vm.Vector3(side * (hw - 2.2), 0, -2.5),
              motion: motion,
            ),
          );
          root.add(
            VrShapeTemplates.cableArc(
              name: 'hangar_cable_$side',
              from: vm.Vector3(side * (hw - 0.3), height - 0.4, -hd + 1.5),
              to: vm.Vector3(side * (hw - 0.3), height - 0.4, hd - 1.5),
              sag: 0.9,
              color: const Color(0xFF00E5FF),
            ),
          );
        }

      case VrRoomPreset.torchDungeon:
        for (var i = 0; i < 2; i++) {
          final z = -3.8 + i * 5.0;
          for (final side in const [-1.0, 1.0]) {
            root.add(
              VrNatureKit.brazierTorch(
                name: 'dungeon_brazier_${i}_$side',
                position: vm.Vector3(side * (hw - 2.0), 0, z),
                motion: motion,
                addPointLight: i == 0 && side < 0,
              ),
            );
          }
        }
        root.add(
          VrPropKit.treasureChest(
            position: vm.Vector3(0, 0, -hd + 2.4),
            motion: motion,
          ).root,
        );
        root.add(
          VrPropKit.weaponRack(
            position: vm.Vector3(-hw + 1.6, 0, -hd + 2.6),
          ),
        );

      case VrRoomPreset.glacialSanctuary:
        for (final side in const [-1.0, 1.0]) {
          root.add(
            VrNatureKit.tree(
              name: 'glacial_crystal_tree_$side',
              style: VrTreeStyle.crystal,
              height: 3.8,
              seed: side < 0 ? 11 : 29,
              position: vm.Vector3(side * (hw - 2.4), 0, -3.2),
              motion: motion,
            ),
          );
        }
        root.add(
          VrPropKit.hologramPedestal(
            accent: accentColor,
            position: vm.Vector3(0, 0, -hd + 2.8),
            motion: motion,
          ),
        );

      case VrRoomPreset.grandmasterLibrary:
        final brass = VrMaterialKit.brushedGold().material;
        for (var i = 0; i < 3; i++) {
          final z = -4.2 + i * 4.2;
          for (final side in const [-1.0, 1.0]) {
            final col = VrShapeTemplates.latheColumn(
              name: 'lib_col_${i}_$side',
              height: height - 0.2,
              radius: 0.28,
              material: floorPreset.material,
            )..localTransform = vm.Matrix4.translationValues(
                side * (hw - 1.5),
                0,
                z,
              );
            root.add(col);
          }
        }
        final chalice = VrShapeTemplates.latheChalice(
          name: 'lib_trophy',
          material: brass,
        )..localTransform = vm.Matrix4.translationValues(0, 1.15, -hd + 3.0);
        root.add(chalice);
        root.add(
          VrPropKit.hologramPedestal(
            accent: accentColor,
            position: vm.Vector3(0, 0, -hd + 3.0),
            motion: motion,
          ),
        );

      case VrRoomPreset.zenPavilion:
        for (final side in const [-1.0, 1.0]) {
          root.add(
            VrNatureKit.tree(
              name: 'zen_sakura_$side',
              style: VrTreeStyle.sakura,
              height: 3.9,
              seed: side < 0 ? 7 : 19,
              position: vm.Vector3(side * (hw - 2.6), 0, -3.5),
              motion: motion,
            ),
          );
          root.add(
            VrNatureKit.rockCluster(
              name: 'zen_rocks_$side',
              count: 3,
              spread: 0.9,
              baseRadius: 0.45,
              seed: side < 0 ? 5 : 13,
            )..localTransform = vm.Matrix4.translationValues(
                side * (hw - 2.4),
                0,
                2.0,
              ),
          );
        }

      case VrRoomPreset.minimalistGallery:
        for (var i = -1; i <= 1; i++) {
          root.add(
            VrPropKit.hologramPedestal(
              name: 'gallery_pedestal_$i',
              accent: i == 0 ? const Color(0xFF00E5FF) : const Color(0xFFA78BFA),
              position: vm.Vector3(i * 3.0, 0, -hd + 3.0),
              motion: motion,
            ),
          );
        }
    }

    if (titleSign3D != null && titleSign3D.trim().isNotEmpty) {
      root.add(
        VrPropKit.floatingSign3D(
          titleSign3D.trim(),
          accent: accentColor,
          position: vm.Vector3(0, math.min(height - 1.1, 3.6), -hd + 1.4),
          motion: motion,
        ),
      );
    }

    scene.add(root);
    final assembly = VrRoomAssembly(
      preset: preset,
      root: root,
      look: look,
      motion: motion,
      spawnPosition: vm.Vector3(0, 1.65, hd * 0.35),
      materialPresets: presets,
    );
    if (dressTexturesAsync) {
      assembly.dressPbrTextures();
    }
    return assembly;
  }
}
