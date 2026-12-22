import 'dart:async';

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vrlizate_scene/vrlizate_scene.dart';

/// Descriptor pairing an instant frame-0 [PhysicallyBasedMaterial] with an
/// optional procedural [PbrTextureRequest] for asynchronous ASTC/KTX2 upgrade.
class VrMaterialPreset {
  const VrMaterialPreset({
    required this.name,
    required this.material,
    this.textureRequest,
    this.tileMeters = 2.0,
  });

  final String name;
  final PhysicallyBasedMaterial material;
  final PbrTextureRequest? textureRequest;
  final double tileMeters;

  /// Asynchronously applies the associated seamless procedural PBR maps
  /// (albedo, tangent-space normal, Toksvig ORM) via [PbrTextureLibrary] when
  /// [Scene.isReadyToRender] is available. Safe to fire-and-forget.
  Future<bool> dress({
    double widthMeters = 2.0,
    double heightMeters = 2.0,
    bool Function()? isCurrent,
    VrQualityTier? qualityTier,
  }) async {
    final req = textureRequest;
    if (req == null) return false;
    return PbrTextureLibrary.apply(
      material,
      req,
      isCurrent: isCurrent ?? () => true,
      tiles: PbrTextureLibrary.tilesFor(
        widthMeters,
        heightMeters,
        tileMeters: tileMeters,
      ),
      qualityTier: qualityTier,
    );
  }
}

/// One-line PBR material presets, palette-swap cloning, and procedural ASTC/KTX2
/// surface dressing for VRlizate 3D experiences.
///
/// Inspired by Filament/Thermion master-material instances and OpenWorldDart
/// runtime texture remapping: every preset renders with tuned linear PBR color
/// on frame 0 and can optionally upgrade to seamless procedural normal/ORM maps
/// without blocking the UI isolate.
abstract final class VrMaterialKit {
  static vm.Vector4 _color4(Color c, {double alpha = 1.0}) =>
      vm.Vector4(c.r, c.g, c.b, alpha);

  /// Creates a base PBR material from a Flutter [Color] with optional clearcoat,
  /// sheen, emissive glow, and blending.
  static PhysicallyBasedMaterial pbr(
    Color color, {
    double roughness = 0.65,
    double metallic = 0.0,
    double clearcoat = 0.0,
    double clearcoatRoughness = 0.12,
    Color? emissive,
    double emissiveStrength = 1.0,
    Color? sheen,
    double sheenRoughness = 0.55,
    double alpha = 1.0,
    bool useVertexColors = false,
  }) {
    final hasClearcoat = clearcoat > 0.0;
    final hasSheen = sheen != null;
    final definition = switch ((hasClearcoat, hasSheen)) {
      (true, true) => VrPbrDefinitions.clearcoatSheen,
      (true, false) => VrPbrDefinitions.clearcoat,
      (false, true) => VrPbrDefinitions.sheen,
      (false, false) => VrPbrDefinitions.standard,
    };
    final mat = PhysicallyBasedMaterial(definition: definition)
      ..baseColorFactor = _color4(color, alpha: alpha)
      ..roughnessFactor = roughness
      ..metallicFactor = metallic
      ..vertexColorWeight = useVertexColors ? 1.0 : 0.0;
    if (hasClearcoat) {
      mat
        ..clearcoat = clearcoat
        ..clearcoatRoughness = clearcoatRoughness;
    }
    if (alpha < 0.999) {
      mat.alphaMode = AlphaMode.blend;
    }
    if (emissive != null && emissiveStrength > 0) {
      mat.emissiveFactor = vm.Vector4(
        emissive.r * emissiveStrength,
        emissive.g * emissiveStrength,
        emissive.b * emissiveStrength,
        1.0,
      );
    }
    if (sheen != null) {
      mat.sheenColor = vm.Vector4(sheen.r, sheen.g, sheen.b, 1.0);
      mat.sheenRoughness = sheenRoughness;
    }
    return mat;
  }

  /// Palette-swap clone of an existing PBR material (inspired by Thermion
  /// material instances & OpenWorldDart runtime skin remapping) so cloned
  /// props/enemies share geometry with distinct visual identities.
  static PhysicallyBasedMaterial withTint(
    PhysicallyBasedMaterial source,
    Color tint, {
    double? roughness,
    double? metallic,
    Color? emissive,
    double emissiveStrength = 1.0,
  }) {
    final clone = PhysicallyBasedMaterial(definition: source.definition)
      ..baseColorFactor = _color4(tint, alpha: source.baseColorFactor.a)
      ..roughnessFactor = roughness ?? source.roughnessFactor
      ..metallicFactor = metallic ?? source.metallicFactor
      ..vertexColorWeight = source.vertexColorWeight
      ..alphaMode = source.alphaMode;
    if (source.clearcoat > 0) {
      clone
        ..clearcoat = source.clearcoat
        ..clearcoatRoughness = source.clearcoatRoughness;
    }
    if (source.sheenColor.x != 0 ||
        source.sheenColor.y != 0 ||
        source.sheenColor.z != 0) {
      clone
        ..sheenColor = source.sheenColor.clone()
        ..sheenRoughness = source.sheenRoughness;
    }
    if (emissive != null) {
      clone.emissiveFactor = vm.Vector4(
        emissive.r * emissiveStrength,
        emissive.g * emissiveStrength,
        emissive.b * emissiveStrength,
        1.0,
      );
    } else {
      clone.emissiveFactor = source.emissiveFactor.clone();
    }
    return clone;
  }

  /// Warm European oak wood planks.
  static VrMaterialPreset oakWood({
    Color color = const Color(0xFF8B5E3C),
    int seed = 11,
  }) => VrMaterialPreset(
    name: 'oak_wood',
    material: pbr(color, roughness: 0.58, metallic: 0.02),
    textureRequest: PbrTextureRequest(
      PbrSurface.planks,
      seed: seed,
      primary: color.toARGB32(),
      secondary: const Color(0xFF4A2E1B).toARGB32(),
      repeats: 4,
    ),
    tileMeters: 1.8,
  );

  /// Natural deeply furrowed tree bark.
  static VrMaterialPreset treeBark({
    Color color = const Color(0xFF5D4037),
    int seed = 19,
  }) => VrMaterialPreset(
    name: 'tree_bark',
    material: pbr(color, roughness: 0.88, metallic: 0.0),
    textureRequest: PbrTextureRequest(
      PbrSurface.treeBark,
      seed: seed,
      primary: color.toARGB32(),
      secondary: const Color(0xFF2B1B14).toARGB32(),
      repeats: 4,
    ),
    tileMeters: 1.2,
  );

  /// Polished cream or dark architectural marble with subtle clearcoat.
  static VrMaterialPreset polishedMarble({
    Color color = const Color(0xFFEAE3D7),
    Color veinColor = const Color(0xFF9E9487),
    int seed = 23,
  }) => VrMaterialPreset(
    name: 'polished_marble',
    material: pbr(color, roughness: 0.24, metallic: 0.04, clearcoat: 0.55),
    textureRequest: PbrTextureRequest(
      PbrSurface.marble,
      seed: seed,
      primary: color.toARGB32(),
      secondary: veinColor.toARGB32(),
      repeats: 3,
    ),
    tileMeters: 2.5,
  );

  /// Weathered medieval dungeon / courtyard mossy cobblestones.
  static VrMaterialPreset mossyStone({
    Color stoneColor = const Color(0xFF6B7280),
    Color mossColor = const Color(0xFF3F6212),
    int seed = 31,
  }) => VrMaterialPreset(
    name: 'mossy_stone',
    material: pbr(stoneColor, roughness: 0.82, metallic: 0.02),
    textureRequest: PbrTextureRequest(
      PbrSurface.mossyCobble,
      seed: seed,
      primary: stoneColor.toARGB32(),
      secondary: mossColor.toARGB32(),
      repeats: 4,
    ),
    tileMeters: 2.0,
  );

  /// Anisotropic brushed champagne gold / bronze alloy.
  static VrMaterialPreset brushedGold({
    Color color = const Color(0xFFE6C267),
    int seed = 37,
  }) => VrMaterialPreset(
    name: 'brushed_gold',
    material: pbr(color, roughness: 0.26, metallic: 0.94, clearcoat: 0.25),
    textureRequest: PbrTextureRequest(
      PbrSurface.brushedGold,
      seed: seed,
      primary: color.toARGB32(),
      secondary: const Color(0xFF9C7A2F).toARGB32(),
      repeats: 4,
    ),
    tileMeters: 1.0,
  );

  /// Anodized dark sci-fi armor/hull plating.
  static VrMaterialPreset anodizedCyber({
    Color color = const Color(0xFF28384D),
    Color accent = const Color(0xFF00E5FF),
    int seed = 43,
  }) => VrMaterialPreset(
    name: 'anodized_cyber',
    material: pbr(color, roughness: 0.34, metallic: 0.78, clearcoat: 0.30),
    textureRequest: PbrTextureRequest(
      PbrSurface.techPanels,
      seed: seed,
      primary: color.toARGB32(),
      secondary: accent.toARGB32(),
      repeats: 3,
    ),
    tileMeters: 2.2,
  );

  /// Cyberpunk PCB circuit traces with subtle neon glow.
  static VrMaterialPreset neonCircuit({
    Color boardColor = const Color(0xFF0E172A),
    Color traceColor = const Color(0xFF00E5FF),
    double emissiveStrength = 0.55,
    int seed = 53,
  }) => VrMaterialPreset(
    name: 'neon_circuit',
    material: pbr(
      boardColor,
      roughness: 0.38,
      metallic: 0.55,
      emissive: traceColor,
      emissiveStrength: emissiveStrength,
    ),
    textureRequest: PbrTextureRequest(
      PbrSurface.circuitNeon,
      seed: seed,
      primary: boardColor.toARGB32(),
      secondary: traceColor.toARGB32(),
      repeats: 5,
    ),
    tileMeters: 1.5,
  );

  /// Faceted Voronoi glacial crystal / gemstone with glossy clearcoat.
  static VrMaterialPreset frostedCrystal({
    Color color = const Color(0xFF67E8F9),
    double alpha = 0.86,
    double emissiveStrength = 0.45,
    int seed = 61,
  }) => VrMaterialPreset(
    name: 'frosted_crystal',
    material: pbr(
      color,
      roughness: 0.16,
      metallic: 0.14,
      clearcoat: 0.90,
      clearcoatRoughness: 0.08,
      emissive: color,
      emissiveStrength: emissiveStrength,
      alpha: alpha,
    ),
    textureRequest: PbrTextureRequest(
      PbrSurface.voronoiCrystal,
      seed: seed,
      primary: color.toARGB32(),
      secondary: const Color(0xFFE0F7FA).toARGB32(),
      repeats: 4,
    ),
    tileMeters: 1.4,
  );

  /// Cooled volcanic basalt plates fractured by glowing molten magma.
  static VrMaterialPreset volcanicMagma({
    Color rockColor = const Color(0xFF231F24),
    Color magmaColor = const Color(0xFFFF5A1F),
    double emissiveStrength = 0.65,
    int seed = 67,
  }) => VrMaterialPreset(
    name: 'volcanic_magma',
    material: pbr(
      rockColor,
      roughness: 0.72,
      metallic: 0.08,
      emissive: magmaColor,
      emissiveStrength: emissiveStrength,
    ),
    textureRequest: PbrTextureRequest(
      PbrSurface.magmaCracks,
      seed: seed,
      primary: rockColor.toARGB32(),
      secondary: magmaColor.toARGB32(),
      repeats: 3,
    ),
    tileMeters: 2.0,
  );

  /// Soft woven velvet / lounge fabric with directional sheen.
  static VrMaterialPreset velvetFabric({
    Color color = const Color(0xFF1F4E46),
    int seed = 71,
  }) => VrMaterialPreset(
    name: 'velvet_fabric',
    material: pbr(
      color,
      roughness: 0.90,
      metallic: 0.0,
      sheen: Color.lerp(color, const Color(0xFFFFFFFF), 0.35),
      sheenRoughness: 0.42,
    ),
    textureRequest: PbrTextureRequest(
      PbrSurface.fabric,
      seed: seed,
      primary: color.toARGB32(),
      secondary: const Color(0xFF102A25).toARGB32(),
      repeats: 6,
    ),
    tileMeters: 1.2,
  );

  /// Translucent holographic glass / energy barrier material.
  static VrMaterialPreset hologramGlass({
    Color color = const Color(0xFF38BDF8),
    double alpha = 0.36,
    double emissiveStrength = 0.95,
  }) => VrMaterialPreset(
    name: 'hologram_glass',
    material: pbr(
      color,
      roughness: 0.12,
      metallic: 0.15,
      clearcoat: 0.85,
      emissive: color,
      emissiveStrength: emissiveStrength,
      alpha: alpha,
    ),
  );

  /// Crisp emissive neon accent tuned for selective VR Bloom (`strength >= 1.3`).
  static VrMaterialPreset neonGlow({
    Color color = const Color(0xFF00E5FF),
    double strength = 1.45,
  }) => VrMaterialPreset(
    name: 'neon_glow',
    material: pbr(
      color,
      roughness: 0.18,
      metallic: 0.25,
      emissive: color,
      emissiveStrength: strength,
    ),
  );

  /// Vertex-colored organic terrain material (pairs with [VrShapeTemplates.terrainPatch]).
  static PhysicallyBasedMaterial vertexColorTerrain({
    double roughness = 0.84,
    double metallic = 0.02,
  }) => pbr(
    const Color(0xFFFFFFFF),
    roughness: roughness,
    metallic: metallic,
    useVertexColors: true,
  );

  /// Fires async procedural ASTC/KTX2 upgrades for all presets in [presets].
  static void dressAllAsync(
    Iterable<VrMaterialPreset> presets, {
    VrQualityTier? qualityTier,
  }) {
    for (final preset in presets) {
      if (preset.textureRequest != null) {
        unawaited(preset.dress(qualityTier: qualityTier));
      }
    }
  }
}
