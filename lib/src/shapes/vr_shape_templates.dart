import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart' hide LatheGeometry;
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vrlizate_scene/vrlizate_scene.dart';

import '../materials/vr_material_kit.dart';

/// Biome color grading applied via vertex-color height + slope splat blending
/// in [VrShapeTemplates.terrainPatch].
enum VrTerrainBiome {
  emerald,
  alpine,
  desert,
  volcanic,
  glacial,
}

/// Pure-Dart vertex buffers returned by headless procedural geometry builders.
final class VrProceduralMeshArrays {
  const VrProceduralMeshArrays({
    required this.positions,
    required this.normals,
    required this.texCoords,
    required this.indices,
    this.colors,
  });

  final Float32List positions;
  final Float32List normals;
  final Float32List texCoords;
  final List<int> indices;
  final Float32List? colors;

  int get vertexCount => positions.length ~/ 3;
  int get triangleCount => indices.length ~/ 3;

  MeshGeometry toGeometry() => MeshGeometry.fromArrays(
    positions: positions,
    normals: normals,
    texCoords: texCoords,
    colors: colors,
    indices: indices,
  );
}

/// High-level procedural 3D shape templates unlocking `flutter_scene`'s
/// `TubeGeometry`, `ExtrudeGeometry`, `RibbonGeometry`, `LatheGeometry`,
/// FBM-displaced organic rocks, heightmap splat terrains, and 3D vector text.
abstract final class VrShapeTemplates {
  // ── 1. Organic FBM-Displaced 3D Rock / Asteroid ───────────────────────────

  /// Builds pure-Dart vertex arrays for an organic jagged rock/boulder by
  /// displacing an subdivided sphere with deterministic 3D fractal value noise.
  static VrProceduralMeshArrays rockArrays({
    double radius = 0.85,
    int seed = 7,
    double jaggedness = 0.28,
    int latitudeSegments = 12,
    int longitudeSegments = 16,
  }) {
    final latCount = latitudeSegments.clamp(6, 32);
    final lonCount = longitudeSegments.clamp(8, 48);
    final vertCount = (latCount + 1) * (lonCount + 1);
    final positions = Float32List(vertCount * 3);
    final texCoords = Float32List(vertCount * 2);
    final indices = <int>[];

    var vi = 0;
    for (var y = 0; y <= latCount; y++) {
      final v = y / latCount;
      final phi = v * math.pi;
      final sinPhi = math.sin(phi);
      final cosPhi = math.cos(phi);
      for (var x = 0; x <= lonCount; x++) {
        final u = x / lonCount;
        final theta = u * math.pi * 2.0;
        final nx = sinPhi * math.cos(theta);
        final ny = cosPhi;
        final nz = sinPhi * math.sin(theta);

        final n1 = _noise3(nx * 2.1, ny * 2.1, nz * 2.1, seed);
        final n2 = _noise3(nx * 4.4, ny * 4.4, nz * 4.4, seed + 31);
        final disp = 1.0 + ((n1 * 0.68 + n2 * 0.32) - 0.5) * 2.0 * jaggedness;
        // Slightly flatten bottom so boulders rest naturally on the ground.
        final yScale = ny < -0.25 ? 0.72 : 1.0;

        positions[vi * 3] = nx * radius * disp;
        positions[vi * 3 + 1] = ny * radius * disp * yScale;
        positions[vi * 3 + 2] = nz * radius * disp;
        texCoords[vi * 2] = u * 2.0;
        texCoords[vi * 2 + 1] = v * 2.0;
        vi++;
      }
    }

    final stride = lonCount + 1;
    for (var y = 0; y < latCount; y++) {
      for (var x = 0; x < lonCount; x++) {
        final a = y * stride + x;
        final b = a + 1;
        final c = (y + 1) * stride + x;
        final d = c + 1;
        if (y > 0) {
          indices.addAll([a, c, b]);
        }
        if (y < latCount - 1) {
          indices.addAll([b, c, d]);
        }
      }
    }

    final normals = _computeSmoothNormals(positions, indices);
    return VrProceduralMeshArrays(
      positions: positions,
      normals: normals,
      texCoords: texCoords,
      indices: indices,
    );
  }

  /// Creates an organic 3D rock/boulder [Node].
  static Node rock({
    String name = 'vr_rock',
    double radius = 0.85,
    int seed = 7,
    double jaggedness = 0.28,
    PhysicallyBasedMaterial? material,
  }) {
    final arrays = rockArrays(
      radius: radius,
      seed: seed,
      jaggedness: jaggedness,
    );
    final mat = material ?? VrMaterialKit.mossyStone(seed: seed).material;
    return Node(name: name, mesh: Mesh(arrays.toGeometry(), mat));
  }

  // ── 2. Heightmap Terrain with Slope & Elevation Vertex-Color Splatting ────

  /// Generates vertex arrays for a continuous heightmap terrain patch with
  /// smooth normals and automatic biome vertex-color splat blending (lowlands,
  /// steep rock cliffs, peaks, and valley ambient occlusion).
  static VrProceduralMeshArrays terrainPatchArrays({
    double width = 36.0,
    double depth = 36.0,
    int segmentsX = 32,
    int segmentsZ = 32,
    double Function(double x, double z)? heightFn,
    VrTerrainBiome biome = VrTerrainBiome.emerald,
    int seed = 17,
  }) {
    final sx = segmentsX.clamp(4, 128);
    final sz = segmentsZ.clamp(4, 128);
    final cols = sx + 1;
    final rows = sz + 1;
    final vertCount = cols * rows;
    final positions = Float32List(vertCount * 3);
    final texCoords = Float32List(vertCount * 2);
    final colors = Float32List(vertCount * 4);
    final indices = <int>[];

    double sampleHeight(double x, double z) {
      if (heightFn != null) return heightFn(x, z);
      final h1 = _noise3(x * 0.08, 0.0, z * 0.08, seed) * 3.4;
      final h2 = _noise3(x * 0.21, 1.3, z * 0.21, seed + 19) * 1.1;
      // Keep central 4m spawn plaza gently leveled.
      final dist = math.sqrt(x * x + z * z);
      final plazaBlend = ((dist - 3.5) / 5.5).clamp(0.0, 1.0);
      return (h1 + h2 - 1.6) * plazaBlend * plazaBlend;
    }

    var minH = double.infinity;
    var maxH = double.negativeInfinity;
    var vi = 0;
    for (var iz = 0; iz <= sz; iz++) {
      final vz = iz / sz;
      final z = (vz - 0.5) * depth;
      for (var ix = 0; ix <= sx; ix++) {
        final ux = ix / sx;
        final x = (ux - 0.5) * width;
        final y = sampleHeight(x, z);
        if (y < minH) minH = y;
        if (y > maxH) maxH = y;
        positions[vi * 3] = x;
        positions[vi * 3 + 1] = y;
        positions[vi * 3 + 2] = z;
        texCoords[vi * 2] = ux * 6.0;
        texCoords[vi * 2 + 1] = vz * 6.0;
        vi++;
      }
    }

    for (var iz = 0; iz < sz; iz++) {
      for (var ix = 0; ix < sx; ix++) {
        final a = iz * cols + ix;
        final b = a + 1;
        final c = (iz + 1) * cols + ix;
        final d = c + 1;
        indices.addAll([a, c, b, b, c, d]);
      }
    }

    final normals = _computeSmoothNormals(positions, indices);
    final (lowCol, cliffCol, peakCol) = switch (biome) {
      VrTerrainBiome.emerald => (
        const Color(0xFF3A7D44),
        const Color(0xFF6B6E70),
        const Color(0xFF9AC96B),
      ),
      VrTerrainBiome.alpine => (
        const Color(0xFF477A4E),
        const Color(0xFF5D6570),
        const Color(0xFFEAF4FB),
      ),
      VrTerrainBiome.desert => (
        const Color(0xFFD9AE7E),
        const Color(0xFFA8643B),
        const Color(0xFFF3D5A5),
      ),
      VrTerrainBiome.volcanic => (
        const Color(0xFF2B262B),
        const Color(0xFF4B2822),
        const Color(0xFFFF6A28),
      ),
      VrTerrainBiome.glacial => (
        const Color(0xFF4F8CA8),
        const Color(0xFF28556F),
        const Color(0xFFE4F7FF),
      ),
    };

    final hSpan = math.max(0.01, maxH - minH);
    for (var i = 0; i < vertCount; i++) {
      final hNorm = ((positions[i * 3 + 1] - minH) / hSpan).clamp(0.0, 1.0);
      final ny = normals[i * 3 + 1].clamp(0.0, 1.0);
      final slope = (1.0 - ny) * 2.4;
      final cliffWeight = slope.clamp(0.0, 1.0);
      final peakWeight = ((hNorm - 0.62) / 0.34).clamp(0.0, 1.0);
      final base = Color.lerp(lowCol, peakCol, peakWeight)!;
      final blended = Color.lerp(base, cliffCol, cliffWeight)!;
      final ao = (0.78 + 0.22 * hNorm).clamp(0.72, 1.0);
      colors[i * 4] = blended.r * ao;
      colors[i * 4 + 1] = blended.g * ao;
      colors[i * 4 + 2] = blended.b * ao;
      colors[i * 4 + 3] = 1.0;
    }

    return VrProceduralMeshArrays(
      positions: positions,
      normals: normals,
      texCoords: texCoords,
      colors: colors,
      indices: indices,
    );
  }

  /// Creates a vertex-color splat-blended 3D terrain [Node].
  static Node terrainPatch({
    String name = 'vr_terrain_patch',
    double width = 36.0,
    double depth = 36.0,
    int segmentsX = 32,
    int segmentsZ = 32,
    double Function(double x, double z)? heightFn,
    VrTerrainBiome biome = VrTerrainBiome.emerald,
    int seed = 17,
    PhysicallyBasedMaterial? material,
  }) {
    final arrays = terrainPatchArrays(
      width: width,
      depth: depth,
      segmentsX: segmentsX,
      segmentsZ: segmentsZ,
      heightFn: heightFn,
      biome: biome,
      seed: seed,
    );
    return Node(
      name: name,
      mesh: Mesh(
        arrays.toGeometry(),
        material ?? VrMaterialKit.vertexColorTerrain(),
      ),
    );
  }

  // ── 3. Tubes, Cables & Slash Ribbons (`TubeGeometry` / `RibbonGeometry`) ──

  /// Smooth glowing or metallic 3D tube swept along [controlPoints].
  static Node neonTube({
    String name = 'vr_neon_tube',
    required List<vm.Vector3> controlPoints,
    double radius = 0.045,
    int radialSegments = 10,
    int stations = 28,
    Color color = const Color(0xFF00E5FF),
    PhysicallyBasedMaterial? material,
  }) {
    final path = controlPoints.length >= 3
        ? CatmullRomPath(controlPoints)
        : PolylinePath(controlPoints);
    final geom = TubeGeometry(
      path,
      radius: radius,
      radialSegments: radialSegments,
      stations: stations,
    );
    final mat = material ?? VrMaterialKit.neonGlow(color: color).material;
    return Node(name: name, mesh: Mesh(geom, mat));
  }

  /// Suspended catenary cable / vine hanging between [from] and [to] with [sag].
  static Node cableArc({
    String name = 'vr_cable_arc',
    required vm.Vector3 from,
    required vm.Vector3 to,
    double sag = 0.65,
    double radius = 0.025,
    Color color = const Color(0xFF334155),
    PhysicallyBasedMaterial? material,
  }) {
    final mid = (from + to) * 0.5;
    mid.y -= sag;
    final q1 = vm.Vector3(
      from.x * 0.75 + to.x * 0.25,
      from.y * 0.75 + to.y * 0.25 - sag * 0.72,
      from.z * 0.75 + to.z * 0.25,
    );
    final q3 = vm.Vector3(
      from.x * 0.25 + to.x * 0.75,
      from.y * 0.25 + to.y * 0.75 - sag * 0.72,
      from.z * 0.25 + to.z * 0.75,
    );
    return neonTube(
      name: name,
      controlPoints: [from, q1, mid, q3, to],
      radius: radius,
      radialSegments: 8,
      stations: 20,
      material: material ?? VrMaterialKit.pbr(color, roughness: 0.6, metallic: 0.3),
    );
  }

  /// Swept ribbon arc ideal for KS31-04 sword slash trails, magic spells, and
  /// racing boost lanes (`RibbonGeometry`).
  static Node slashTrail({
    String name = 'vr_slash_trail',
    required List<vm.Vector3> points,
    double width = 0.22,
    int stations = 24,
    Color color = const Color(0xFF38BDF8),
    PhysicallyBasedMaterial? material,
  }) {
    final path = points.length >= 3
        ? CatmullRomPath(points)
        : PolylinePath(points);
    final geom = RibbonGeometry(
      path,
      width: width,
      stations: stations,
      alignment: RibbonAlignment.path,
    );
    final mat =
        material ??
        VrMaterialKit.hologramGlass(
          color: color,
          alpha: 0.72,
          emissiveStrength: 1.4,
        ).material;
    return Node(name: name, mesh: Mesh(geom, mat));
  }

  // ── 4. Extruded Silhouettes (`ExtrudeGeometry`) & Lathe Profiles ──────────

  /// Extrudes a closed convex 2D [profile] along Z by [depth].
  static MeshGeometry extrudedProfile(
    List<vm.Vector2> profile, {
    double depth = 0.14,
  }) {
    final half = depth * 0.5;
    return ExtrudeGeometry(
      PolylinePath([vm.Vector3(0, 0, -half), vm.Vector3(0, 0, half)]),
      profile: profile,
      stations: 2,
      caps: true,
    );
  }

  /// 2D blade silhouette profile used by [extrudedBlade].
  static List<vm.Vector2> bladeProfile({
    double length = 0.92,
    double width = 0.10,
  }) {
    final hw = width * 0.5;
    return [
      vm.Vector2(-hw * 0.75, 0.0),
      vm.Vector2(hw * 0.75, 0.0),
      vm.Vector2(hw, length * 0.74),
      vm.Vector2(0.0, length),
      vm.Vector2(-hw, length * 0.74),
    ];
  }

  /// Sculpted diamond/tapered sword blade via `ExtrudeGeometry`.
  static Node extrudedBlade({
    String name = 'vr_blade',
    double length = 0.92,
    double width = 0.10,
    double thickness = 0.028,
    PhysicallyBasedMaterial? material,
  }) {
    final geom = extrudedProfile(
      bladeProfile(length: length, width: width),
      depth: thickness,
    );
    final mat =
        material ??
        VrMaterialKit.pbr(
          const Color(0xFFDDE7F2),
          roughness: 0.18,
          metallic: 0.94,
          clearcoat: 0.5,
        );
    return Node(name: name, mesh: Mesh(geom, mat));
  }

  /// 2D heraldic shield contour used by [extrudedShield].
  static List<vm.Vector2> shieldProfile({
    double width = 0.48,
    double height = 0.62,
  }) {
    final hw = width * 0.5;
    final hh = height * 0.5;
    return [
      vm.Vector2(-hw, hh),
      vm.Vector2(hw, hh),
      vm.Vector2(hw * 0.92, -hh * 0.15),
      vm.Vector2(0.0, -hh),
      vm.Vector2(-hw * 0.92, -hh * 0.15),
    ];
  }

  /// Heraldic pointed shield via `ExtrudeGeometry`.
  static Node extrudedShield({
    String name = 'vr_shield',
    double width = 0.48,
    double height = 0.62,
    double thickness = 0.045,
    PhysicallyBasedMaterial? material,
  }) {
    final geom = extrudedProfile(
      shieldProfile(width: width, height: height),
      depth: thickness,
    );
    final mat =
        material ??
        VrMaterialKit.anodizedCyber(
          color: const Color(0xFF1E3A8A),
          accent: const Color(0xFFE6C267),
        ).material;
    return Node(name: name, mesh: Mesh(geom, mat));
  }

  /// Counts total 3D bar segments that [text3D] generates for [text] (CPU-safe).
  static int text3DSegmentCount(String text) {
    var total = 0;
    for (final ch in text.toUpperCase().split('')) {
      if (ch == ' ') continue;
      total += (_glyphSegments[ch] ?? _glyphSegments['-']!).length;
    }
    return total;
  }

  /// Classical fluted/turned stone column via [LatheGeometry].
  static Node latheColumn({
    String name = 'vr_column',
    double height = 3.6,
    double radius = 0.28,
    int segments = 20,
    PhysicallyBasedMaterial? material,
  }) {
    final geom = LatheGeometry.revolve([
      vm.Vector2(radius * 1.42, 0.0),
      vm.Vector2(radius * 1.42, height * 0.06),
      vm.Vector2(radius * 1.15, height * 0.10),
      vm.Vector2(radius * 0.95, height * 0.14),
      vm.Vector2(radius * 0.86, height * 0.86),
      vm.Vector2(radius * 1.12, height * 0.91),
      vm.Vector2(radius * 1.38, height * 0.95),
      vm.Vector2(radius * 1.38, height),
      vm.Vector2(0.0, height),
    ], segments: segments);
    final mat = material ?? VrMaterialKit.polishedMarble().material;
    return Node(name: name, mesh: Mesh(geom, mat));
  }

  /// Sculpted chalice / trophy / vase profile via [LatheGeometry].
  static Node latheChalice({
    String name = 'vr_chalice',
    double height = 0.42,
    double radius = 0.14,
    PhysicallyBasedMaterial? material,
  }) {
    final geom = LatheGeometry.revolve([
      vm.Vector2(radius * 0.72, 0.0),
      vm.Vector2(radius * 0.64, height * 0.08),
      vm.Vector2(radius * 0.22, height * 0.18),
      vm.Vector2(radius * 0.18, height * 0.46),
      vm.Vector2(radius * 0.88, height * 0.68),
      vm.Vector2(radius * 1.00, height * 0.96),
      vm.Vector2(radius * 0.88, height),
    ], segments: 20);
    final mat = material ?? VrMaterialKit.brushedGold().material;
    return Node(name: name, mesh: Mesh(geom, mat));
  }

  // ── 5. Pure-Dart 3D Extruded Block Typography (`text3D`) ──────────────────

  /// Renders crisp real 3D metallic or neon block typography (`A-Z`, `0-9`,
  /// `-`, `!`, `.`, `:`) built from extruded bar segments — zero font file
  /// dependencies, centered horizontally at `(0, 0, 0)`.
  static Node text3D(
    String text, {
    String name = 'vr_text_3d',
    double letterHeight = 0.36,
    double depth = 0.08,
    double letterSpacing = 0.08,
    PhysicallyBasedMaterial? material,
  }) {
    final root = Node(name: name);
    final clean = text.toUpperCase();
    if (clean.isEmpty) return root;
    final mat = material ?? VrMaterialKit.brushedGold().material;
    final glyphW = letterHeight * 0.62;
    final stroke = letterHeight * 0.15;
    final step = glyphW + letterSpacing;
    final totalW = clean.length * step - letterSpacing;
    final startX = -totalW * 0.5 + glyphW * 0.5;

    for (var i = 0; i < clean.length; i++) {
      final ch = clean[i];
      if (ch == ' ') continue;
      final segs = _glyphSegments[ch] ?? _glyphSegments['-']!;
      final cx = startX + i * step;
      for (var s = 0; s < segs.length; s++) {
        final (x0, y0, x1, y1) = segs[s];
        final ax = (x0 - 0.5) * glyphW;
        final ay = (y0 - 0.5) * letterHeight;
        final bx = (x1 - 0.5) * glyphW;
        final by = (y1 - 0.5) * letterHeight;
        final dx = bx - ax;
        final dy = by - ay;
        final len = math.sqrt(dx * dx + dy * dy) + stroke * 0.7;
        final angle = math.atan2(dy, dx);
        final bar = Node(
          name: '${name}_g${i}_$s',
          mesh: Mesh(CuboidGeometry(vm.Vector3(len, stroke, depth)), mat),
        );
        final m = vm.Matrix4.translationValues(
          cx + (ax + bx) * 0.5,
          (ay + by) * 0.5,
          0.0,
        )..rotateZ(angle);
        bar.localTransform = m;
        root.add(bar);
      }
    }
    return root;
  }

  // Minimal 7-to-9-stroke vector glyph definitions in normalized [0..1]x[0..1].
  static const Map<String, List<(double, double, double, double)>>
  _glyphSegments = {
    'A': [(0, 0, 0.5, 1), (1, 0, 0.5, 1), (0.2, 0.42, 0.8, 0.42)],
    'B': [(0, 0, 0, 1), (0, 1, 0.82, 1), (0, 0.5, 0.82, 0.5), (0, 0, 0.82, 0), (0.82, 1, 0.82, 0.5), (0.88, 0.5, 0.88, 0)],
    'C': [(1, 1, 0, 1), (0, 1, 0, 0), (0, 0, 1, 0)],
    'D': [(0, 0, 0, 1), (0, 1, 0.72, 1), (0.72, 1, 1, 0.72), (1, 0.72, 1, 0.28), (1, 0.28, 0.72, 0), (0.72, 0, 0, 0)],
    'E': [(1, 1, 0, 1), (0, 1, 0, 0), (0, 0.52, 0.8, 0.52), (0, 0, 1, 0)],
    'F': [(1, 1, 0, 1), (0, 1, 0, 0), (0, 0.52, 0.78, 0.52)],
    'G': [(1, 1, 0, 1), (0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 1, 0.48), (1, 0.48, 0.52, 0.48)],
    'H': [(0, 0, 0, 1), (1, 0, 1, 1), (0, 0.5, 1, 0.5)],
    'I': [(0.15, 1, 0.85, 1), (0.5, 1, 0.5, 0), (0.15, 0, 0.85, 0)],
    'J': [(0.2, 1, 1, 1), (0.75, 1, 0.75, 0), (0.75, 0, 0, 0), (0, 0, 0, 0.32)],
    'K': [(0, 0, 0, 1), (0, 0.5, 1, 1), (0, 0.5, 1, 0)],
    'L': [(0, 1, 0, 0), (0, 0, 1, 0)],
    'M': [(0, 0, 0, 1), (0, 1, 0.5, 0.42), (0.5, 0.42, 1, 1), (1, 1, 1, 0)],
    'N': [(0, 0, 0, 1), (0, 1, 1, 0), (1, 0, 1, 1)],
    'O': [(0, 0, 0, 1), (0, 1, 1, 1), (1, 1, 1, 0), (1, 0, 0, 0)],
    'P': [(0, 0, 0, 1), (0, 1, 0.9, 1), (0.9, 1, 0.9, 0.5), (0.9, 0.5, 0, 0.5)],
    'Q': [(0, 0, 0, 1), (0, 1, 1, 1), (1, 1, 1, 0), (1, 0, 0, 0), (0.58, 0.32, 1.05, -0.05)],
    'R': [(0, 0, 0, 1), (0, 1, 0.9, 1), (0.9, 1, 0.9, 0.52), (0.9, 0.52, 0, 0.52), (0.4, 0.52, 1, 0)],
    'S': [(1, 1, 0, 1), (0, 1, 0, 0.52), (0, 0.52, 1, 0.52), (1, 0.52, 1, 0), (1, 0, 0, 0)],
    'T': [(0, 1, 1, 1), (0.5, 1, 0.5, 0)],
    'U': [(0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 1, 1)],
    'V': [(0, 1, 0.5, 0), (1, 1, 0.5, 0)],
    'W': [(0, 1, 0.22, 0), (0.22, 0, 0.5, 0.56), (0.5, 0.56, 0.78, 0), (0.78, 0, 1, 1)],
    'X': [(0, 1, 1, 0), (0, 0, 1, 1)],
    'Y': [(0, 1, 0.5, 0.5), (1, 1, 0.5, 0.5), (0.5, 0.5, 0.5, 0)],
    'Z': [(0, 1, 1, 1), (1, 1, 0, 0), (0, 0, 1, 0)],
    '0': [(0, 0, 0, 1), (0, 1, 1, 1), (1, 1, 1, 0), (1, 0, 0, 0), (0, 0, 1, 1)],
    '1': [(0.25, 0.82, 0.55, 1), (0.55, 1, 0.55, 0), (0.2, 0, 0.9, 0)],
    '2': [(0, 1, 1, 1), (1, 1, 1, 0.5), (1, 0.5, 0, 0.5), (0, 0.5, 0, 0), (0, 0, 1, 0)],
    '3': [(0, 1, 1, 1), (1, 1, 1, 0), (0.2, 0.5, 1, 0.5), (0, 0, 1, 0)],
    '4': [(0, 1, 0, 0.48), (0, 0.48, 1, 0.48), (0.8, 1, 0.8, 0)],
    '5': [(1, 1, 0, 1), (0, 1, 0, 0.52), (0, 0.52, 1, 0.52), (1, 0.52, 1, 0), (1, 0, 0, 0)],
    '6': [(1, 1, 0, 1), (0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 1, 0.5), (1, 0.5, 0, 0.5)],
    '7': [(0, 1, 1, 1), (1, 1, 0.35, 0)],
    '8': [(0, 0, 0, 1), (0, 1, 1, 1), (1, 1, 1, 0), (1, 0, 0, 0), (0, 0.5, 1, 0.5)],
    '9': [(1, 0, 1, 1), (1, 1, 0, 1), (0, 1, 0, 0.52), (0, 0.52, 1, 0.52)],
    '-': [(0.15, 0.5, 0.85, 0.5)],
    '!': [(0.5, 1, 0.5, 0.32), (0.5, 0.08, 0.5, 0.0)],
    '.': [(0.5, 0.08, 0.5, 0.0)],
    ':': [(0.5, 0.72, 0.5, 0.65), (0.5, 0.25, 0.5, 0.18)],
  };

  // ── Internal deterministic 3D value noise & smooth normal calculation ─────

  static double _hash3(int x, int y, int z, int seed) {
    var h = x * 374761393 + y * 668265263 + z * 1274126177 + seed * 1597334677;
    h = (h ^ (h >> 13)) * 1274126177;
    h = h ^ (h >> 16);
    return (h & 0xFFFFFF) / 0x1000000;
  }

  static double _noise3(double x, double y, double z, int seed) {
    final xi = x.floor();
    final yi = y.floor();
    final zi = z.floor();
    final fx = x - xi;
    final fy = y - yi;
    final fz = z - zi;
    final sx = fx * fx * (3.0 - 2.0 * fx);
    final sy = fy * fy * (3.0 - 2.0 * fy);
    final sz = fz * fz * (3.0 - 2.0 * fz);
    double lerp(double a, double b, double t) => a + (b - a) * t;

    final c000 = _hash3(xi, yi, zi, seed);
    final c100 = _hash3(xi + 1, yi, zi, seed);
    final c010 = _hash3(xi, yi + 1, zi, seed);
    final c110 = _hash3(xi + 1, yi + 1, zi, seed);
    final c001 = _hash3(xi, yi, zi + 1, seed);
    final c101 = _hash3(xi + 1, yi, zi + 1, seed);
    final c011 = _hash3(xi, yi + 1, zi + 1, seed);
    final c111 = _hash3(xi + 1, yi + 1, zi + 1, seed);

    final x00 = lerp(c000, c100, sx);
    final x10 = lerp(c010, c110, sx);
    final x01 = lerp(c001, c101, sx);
    final x11 = lerp(c011, c111, sx);
    final y0 = lerp(x00, x10, sy);
    final y1 = lerp(x01, x11, sy);
    return lerp(y0, y1, sz);
  }

  static Float32List _computeSmoothNormals(
    Float32List positions,
    List<int> indices,
  ) {
    final normals = Float32List(positions.length);
    for (var i = 0; i + 2 < indices.length; i += 3) {
      final ia = indices[i] * 3;
      final ib = indices[i + 1] * 3;
      final ic = indices[i + 2] * 3;
      final e1x = positions[ib] - positions[ia];
      final e1y = positions[ib + 1] - positions[ia + 1];
      final e1z = positions[ib + 2] - positions[ia + 2];
      final e2x = positions[ic] - positions[ia];
      final e2y = positions[ic + 1] - positions[ia + 1];
      final e2z = positions[ic + 2] - positions[ia + 2];
      final nx = e1y * e2z - e1z * e2y;
      final ny = e1z * e2x - e1x * e2z;
      final nz = e1x * e2y - e1y * e2x;
      normals[ia] += nx;
      normals[ia + 1] += ny;
      normals[ia + 2] += nz;
      normals[ib] += nx;
      normals[ib + 1] += ny;
      normals[ib + 2] += nz;
      normals[ic] += nx;
      normals[ic + 1] += ny;
      normals[ic + 2] += nz;
    }
    for (var i = 0; i < normals.length; i += 3) {
      final x = normals[i];
      final y = normals[i + 1];
      final z = normals[i + 2];
      final len = math.sqrt(x * x + y * y + z * z);
      if (len > 1e-8) {
        normals[i] = x / len;
        normals[i + 1] = y / len;
        normals[i + 2] = z / len;
      } else {
        normals[i + 1] = 1.0;
      }
    }
    return normals;
  }
}
