import "package:material_ui/material_ui.dart";

/// Compact ornament between the level-complete title and message.
class GardenLeafDivider extends StatelessWidget {
  const GardenLeafDivider({
    super.key,
    this.asset = "assets/art/ornaments/leaf_pair.png",
  });

  /// Each pack includes its own rule between the leaves.
  final String asset;

  @override
  Widget build(BuildContext context) {
    return Center(
      heightFactor: 1,
      child: Image.asset(
        asset,
        width: 112,
        height: 28,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
    );
  }
}
