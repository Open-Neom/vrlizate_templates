import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:vrlizate_scene/vrlizate_scene.dart';
import 'package:vrlizate_templates/vrlizate_templates.dart';

/// Minimal turnkey VRlizate experience built in ~30 lines using
/// `vrlizate_templates`: a torchlit dungeon room with an articulated treasure
/// chest, flickering braziers, a floating 3D title sign, and stylized trees.
class VrTemplateShowroomExample extends StatefulWidget {
  const VrTemplateShowroomExample({super.key});

  @override
  State<VrTemplateShowroomExample> createState() =>
      _VrTemplateShowroomExampleState();
}

class _VrTemplateShowroomExampleState extends State<VrTemplateShowroomExample> {
  final _scene = Scene();
  late final StereoHeadRig _rig;
  late final VrRoomAssembly _room;
  late final VrTreasureChestRig _chest;

  @override
  void initState() {
    super.initState();
    _room = VrRoomKit.build(
      _scene,
      VrRoomPreset.torchDungeon,
      titleSign3D: 'VRLIZATE SDK',
      dressTexturesAsync: true,
    );
    _rig = StereoHeadRig(eyeCenter: _room.spawnPosition);
    _chest = VrPropKit.treasureChest(
      position: vm.Vector3(2.2, 0, -3.5),
      motion: _room.motion,
    );
    _room.root.add(_chest.root);
    _room.root.add(
      VrNatureKit.tree(
        style: VrTreeStyle.crystal,
        height: 3.4,
        position: vm.Vector3(-2.6, 0, -4.0),
        motion: _room.motion,
      ),
    );
  }

  @override
  void dispose() {
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StereoSceneView(
    scene: _scene,
    rig: _rig,
    look: _room.look,
    onGazeSelect: (node) {
      if (node.name.startsWith('vr_treasure_chest')) _chest.toggle();
    },
    onTick: (_, dt) => _room.tick(dt, viewerPosition: _rig.eyeCenter),
  );
}
