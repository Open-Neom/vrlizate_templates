import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Base interface for zero-allocation declarative 3D animation tracks managed
/// by [VrMotionController].
///
/// Inspired by `three_js_animations` (declarative tracks), `openworlddart`
/// (distance-based crowd/prop animation throttling), and `flutter-urdf-parser`
/// (articulated revolute joints with physical angle limits).
abstract class VrMotionTrack {
  /// Optional world anchor used by [VrMotionController] for distance throttling.
  vm.Vector3? get anchorPosition => null;

  /// Advances this track using total [elapsedSeconds] and step [dt].
  void apply(double elapsedSeconds, double dt);
}

/// Smooth sinusoidal vertical bobbing with optional gentle spin around Y.
class VrFloatBobTrack extends VrMotionTrack {
  VrFloatBobTrack({
    required this.node,
    required vm.Vector3 basePosition,
    vm.Vector3? scale,
    this.amplitude = 0.12,
    this.speed = 1.6,
    this.spinSpeed = 0.0,
    this.phase = 0.0,
  }) : _basePosition = basePosition.clone(),
       _scale = (scale ?? vm.Vector3.all(1.0)).clone();

  final Node node;
  final vm.Vector3 _basePosition;
  final vm.Vector3 _scale;
  final double amplitude;
  final double speed;
  final double spinSpeed;
  final double phase;

  final vm.Vector3 _pos = vm.Vector3.zero();
  final vm.Quaternion _rot = vm.Quaternion.identity();
  static final vm.Vector3 _upAxis = vm.Vector3(0, 1, 0);

  @override
  vm.Vector3 get anchorPosition => _basePosition;

  @override
  void apply(double elapsedSeconds, double dt) {
    final dy = math.sin(elapsedSeconds * speed + phase) * amplitude;
    _pos.setValues(_basePosition.x, _basePosition.y + dy, _basePosition.z);
    if (spinSpeed != 0.0) {
      _rot.setAxisAngle(_upAxis, elapsedSeconds * spinSpeed + phase);
    } else {
      _rot.setValues(0, 0, 0, 1);
    }
    node.localTransform.setFromTranslationRotationScale(_pos, _rot, _scale);
  }
}

/// Continuous rotation around an arbitrary unit [axis].
class VrSpinTrack extends VrMotionTrack {
  VrSpinTrack({
    required this.node,
    required vm.Vector3 position,
    vm.Vector3? axis,
    vm.Vector3? scale,
    this.radiansPerSecond = 0.9,
    this.phase = 0.0,
  }) : _position = position.clone(),
       _axis = (axis ?? vm.Vector3(0, 1, 0)).normalized(),
       _scale = (scale ?? vm.Vector3.all(1.0)).clone();

  final Node node;
  final vm.Vector3 _position;
  final vm.Vector3 _axis;
  final vm.Vector3 _scale;
  final double radiansPerSecond;
  final double phase;
  final vm.Quaternion _rot = vm.Quaternion.identity();

  @override
  vm.Vector3 get anchorPosition => _position;

  @override
  void apply(double elapsedSeconds, double dt) {
    _rot.setAxisAngle(_axis, elapsedSeconds * radiansPerSecond + phase);
    node.localTransform.setFromTranslationRotationScale(_position, _rot, _scale);
  }
}

/// Circular/elliptical orbit around [center] with optional vertical wave.
class VrOrbitTrack extends VrMotionTrack {
  VrOrbitTrack({
    required this.node,
    required vm.Vector3 center,
    required this.radiusX,
    double? radiusZ,
    this.bobAmplitude = 0.0,
    this.speed = 1.0,
    this.phase = 0.0,
    vm.Vector3? scale,
  }) : _center = center.clone(),
       radiusZ = radiusZ ?? radiusX,
       _scale = (scale ?? vm.Vector3.all(1.0)).clone();

  final Node node;
  final vm.Vector3 _center;
  final double radiusX;
  final double radiusZ;
  final double bobAmplitude;
  final double speed;
  final double phase;
  final vm.Vector3 _scale;
  final vm.Vector3 _pos = vm.Vector3.zero();
  final vm.Quaternion _rot = vm.Quaternion.identity();
  static final vm.Vector3 _upAxis = vm.Vector3(0, 1, 0);

  @override
  vm.Vector3 get anchorPosition => _center;

  @override
  void apply(double elapsedSeconds, double dt) {
    final angle = elapsedSeconds * speed + phase;
    _pos.setValues(
      _center.x + math.cos(angle) * radiusX,
      _center.y + math.sin(angle * 2.0) * bobAmplitude,
      _center.z + math.sin(angle) * radiusZ,
    );
    _rot.setAxisAngle(_upAxis, -angle);
    node.localTransform.setFromTranslationRotationScale(_pos, _rot, _scale);
  }
}

/// Breathing / pulsing emissive intensity on a [PhysicallyBasedMaterial].
class VrPulseEmissiveTrack extends VrMotionTrack {
  VrPulseEmissiveTrack({
    required this.material,
    vm.Vector3? baseEmissive,
    this.speed = 2.2,
    this.amplitude = 0.25,
    this.phase = 0.0,
    vm.Vector3? anchor,
  }) : _base = (baseEmissive ??
               vm.Vector3(
                 material.emissiveFactor.x,
                 material.emissiveFactor.y,
                 material.emissiveFactor.z,
               ))
           .clone(),
       _anchor = anchor?.clone();

  final PhysicallyBasedMaterial material;
  final vm.Vector3 _base;
  final double speed;
  final double amplitude;
  final double phase;
  final vm.Vector3? _anchor;

  @override
  vm.Vector3? get anchorPosition => _anchor;

  @override
  void apply(double elapsedSeconds, double dt) {
    final k = (1.0 + math.sin(elapsedSeconds * speed + phase) * amplitude)
        .clamp(0.1, 3.0);
    material.emissiveFactor.setValues(
      _base.x * k,
      _base.y * k,
      _base.z * k,
      1.0,
    );
  }
}

/// Organic multi-harmonic flame/torch flicker for emissive embers and optional
/// paired [PointLight].
class VrFlickerEmissiveTrack extends VrMotionTrack {
  VrFlickerEmissiveTrack({
    required this.material,
    this.pointLight,
    this.baseLightIntensity = 3.2,
    vm.Vector3? baseEmissive,
    this.phase = 0.0,
    vm.Vector3? anchor,
  }) : _base = (baseEmissive ??
               vm.Vector3(
                 material.emissiveFactor.x,
                 material.emissiveFactor.y,
                 material.emissiveFactor.z,
               ))
           .clone(),
       _anchor = anchor?.clone();

  final PhysicallyBasedMaterial material;
  final PointLight? pointLight;
  final double baseLightIntensity;
  final vm.Vector3 _base;
  final double phase;
  final vm.Vector3? _anchor;

  @override
  vm.Vector3? get anchorPosition => _anchor;

  @override
  void apply(double elapsedSeconds, double dt) {
    final t = elapsedSeconds + phase;
    final flicker =
        1.0 +
        0.16 * math.sin(t * 7.3) +
        0.11 * math.sin(t * 13.7 + 1.1) +
        0.06 * math.cos(t * 21.1);
    final k = flicker.clamp(0.62, 1.38);
    material.emissiveFactor.setValues(
      _base.x * k,
      _base.y * k,
      _base.z * k,
      1.0,
    );
    pointLight?.intensity = baseLightIntensity * k;
  }
}

/// URDF-inspired articulated revolute hinge joint with physical angle limits
/// and smooth exponential damping — ideal for doors, treasure chests, wall
/// levers, drawbridges, and mechanical panels.
class VrHingeJointTrack extends VrMotionTrack {
  VrHingeJointTrack({
    required this.pivotNode,
    required vm.Vector3 pivotPosition,
    vm.Vector3? hingeAxis,
    this.minDegrees = 0.0,
    this.maxDegrees = 95.0,
    double initialDegrees = 0.0,
    this.damping = 9.0,
    vm.Vector3? scale,
  }) : _pivotPosition = pivotPosition.clone(),
       _hingeAxis = (hingeAxis ?? vm.Vector3(1, 0, 0)).normalized(),
       _scale = (scale ?? vm.Vector3.all(1.0)).clone(),
       _currentDegrees = initialDegrees.clamp(minDegrees, maxDegrees),
       _targetDegrees = initialDegrees.clamp(minDegrees, maxDegrees) {
    _writeTransform();
  }

  final Node pivotNode;
  final vm.Vector3 _pivotPosition;
  final vm.Vector3 _hingeAxis;
  final vm.Vector3 _scale;
  final double minDegrees;
  final double maxDegrees;
  final double damping;

  double _currentDegrees;
  double _targetDegrees;
  final vm.Quaternion _rot = vm.Quaternion.identity();

  double get currentDegrees => _currentDegrees;
  double get targetDegrees => _targetDegrees;
  bool get isOpen => _targetDegrees > (minDegrees + maxDegrees) * 0.5;

  void setTargetDegrees(double degrees) {
    _targetDegrees = degrees.clamp(minDegrees, maxDegrees);
  }

  void open() => setTargetDegrees(maxDegrees);
  void close() => setTargetDegrees(minDegrees);
  void toggle() => isOpen ? close() : open();

  @override
  vm.Vector3 get anchorPosition => _pivotPosition;

  void _writeTransform() {
    _rot.setAxisAngle(_hingeAxis, _currentDegrees * math.pi / 180.0);
    pivotNode.localTransform.setFromTranslationRotationScale(
      _pivotPosition,
      _rot,
      _scale,
    );
  }

  @override
  void apply(double elapsedSeconds, double dt) {
    final diff = _targetDegrees - _currentDegrees;
    if (diff.abs() < 0.02) {
      if (_currentDegrees != _targetDegrees) {
        _currentDegrees = _targetDegrees;
        _writeTransform();
      }
      return;
    }
    final alpha = 1.0 - math.exp(-damping * dt.clamp(0.0, 0.1));
    _currentDegrees += diff * alpha;
    _writeTransform();
  }
}

/// Gentle organic wind sway around a base pivot (trees, banners, hanging signs).
class VrWindSwayTrack extends VrMotionTrack {
  VrWindSwayTrack({
    required this.node,
    required vm.Vector3 basePosition,
    this.maxTiltRadians = 0.045,
    this.speed = 1.35,
    this.phase = 0.0,
    vm.Vector3? scale,
  }) : _basePosition = basePosition.clone(),
       _scale = (scale ?? vm.Vector3.all(1.0)).clone();

  final Node node;
  final vm.Vector3 _basePosition;
  final double maxTiltRadians;
  final double speed;
  final double phase;
  final vm.Vector3 _scale;
  final vm.Quaternion _rot = vm.Quaternion.identity();

  @override
  vm.Vector3 get anchorPosition => _basePosition;

  @override
  void apply(double elapsedSeconds, double dt) {
    final t = elapsedSeconds * speed + phase;
    final pitch = math.sin(t) * maxTiltRadians;
    final roll = math.cos(t * 0.77 + 0.6) * maxTiltRadians * 0.65;
    _rot.setEuler(0.0, pitch, roll);
    node.localTransform.setFromTranslationRotationScale(
      _basePosition,
      _rot,
      _scale,
    );
  }
}

/// Centralized zero-GC animation manager for VRlizate 3D templates with
/// automatic distance-based LOD throttling (inspired by `openworlddart`).
class VrMotionController {
  VrMotionController({
    this.nearFullRateMeters = 8.0,
    this.midHalfRateMeters = 18.0,
  });

  final double nearFullRateMeters;
  final double midHalfRateMeters;
  final List<VrMotionTrack> _tracks = <VrMotionTrack>[];
  double _elapsedSeconds = 0.0;
  int _frameIndex = 0;

  double get elapsedSeconds => _elapsedSeconds;
  int get trackCount => _tracks.length;

  T add<T extends VrMotionTrack>(T track) {
    _tracks.add(track);
    return track;
  }

  void remove(VrMotionTrack track) {
    _tracks.remove(track);
  }

  void clear() {
    _tracks.clear();
  }

  /// Advances all registered tracks. When [viewerPosition] is supplied, distant
  /// tracks beyond [nearFullRateMeters] are automatically throttled to 1/2 or
  /// 1/4 frame rate to protect mobile VR frame budgets.
  void tick(double dt, {vm.Vector3? viewerPosition}) {
    final safeDt = dt.isFinite ? dt.clamp(0.0, 0.1) : 0.0;
    _elapsedSeconds += safeDt;
    _frameIndex++;
    final nearSq = nearFullRateMeters * nearFullRateMeters;
    final midSq = midHalfRateMeters * midHalfRateMeters;

    for (var i = 0; i < _tracks.length; i++) {
      final track = _tracks[i];
      if (viewerPosition != null) {
        final anchor = track.anchorPosition;
        if (anchor != null) {
          final distSq = anchor.distanceToSquared(viewerPosition);
          if (distSq > midSq) {
            if (((_frameIndex + i) & 3) != 0) continue;
          } else if (distSq > nearSq) {
            if (((_frameIndex + i) & 1) != 0) continue;
          }
        }
      }
      track.apply(_elapsedSeconds, safeDt);
    }
  }
}
