import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/appearance_providers.dart';
import '../../domain/vine_skin.dart';

/// Skin picker for the active pack's vine skins.
class VineSkinControl extends ConsumerWidget {
  const VineSkinControl({
    super.key,
    this.showLabels = true,
  });

  /// Settings shows a name on each chip. The pause menu keeps icons.
  final bool showLabels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pack = ref.watch(resolvedAppearancePackProvider);
    final rendered = ref.watch(renderedVineSkinProvider);
    final skins = pack.skinsForPicker();
    final selected = skins.any((skin) => skin.id == rendered.id)
        ? rendered.id
        : skins.first.id;

    void choose(String id) {
      ref.read(vineSkinByPackProvider.notifier).setSkin(pack.id, id);
    }

    if (showLabels) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final skin in skins)
            ChoiceChip(
              avatar: Icon(vineSkinIcon(skin), size: 18),
              label: Text(skin.label),
              selected: selected == skin.id,
              onSelected: (_) => choose(skin.id),
            ),
        ],
      );
    }
    return SegmentedButton<String>(
      showSelectedIcon: false,
      segments: [
        for (final skin in skins)
          ButtonSegment<String>(
            value: skin.id,
            icon: Icon(vineSkinIcon(skin, outlined: true), size: 19),
            tooltip: skin.label,
          ),
      ],
      selected: {selected},
      onSelectionChanged: (selection) => choose(selection.first),
      style: SegmentedButton.styleFrom(
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.comfortable,
      ),
    );
  }
}

/// Short line under the settings heading.
String vineSkinSubtitle(VineSkin skin) {
  if (skin.flat) {
    return 'Crisp stroke. Easier to read on a busy board.';
  }
  if (skin.finish == GardenFinish.woodland) {
    return "Chestnut bark with ivy and fern tips";
  }
  if (skin.finish == GardenFinish.walnut) {
    return "Polished walnut with green leaves and gold inlay";
  }
  return switch (skin.foliage) {
    VineFoliage.leaves => 'Wood trellis with a vine winding through the leaves',
    VineFoliage.blossom => "Watercolor willow with cherry blossoms and buds",
    VineFoliage.glow =>
      "Moonlit pearl with silver leaves and white moonflowers",
    VineFoliage.needles => "Red cedar with pine sprigs and holly berries",
    VineFoliage.none => 'Crisp stroke',
  };
}

IconData vineSkinIcon(VineSkin skin, {bool outlined = false}) {
  if (skin.finish == GardenFinish.woodland) {
    return outlined ? Icons.forest_outlined : Icons.forest;
  }
  if (skin.flat) {
    return outlined ? Icons.grid_view_outlined : Icons.grid_view;
  }
  return switch (skin.foliage) {
    VineFoliage.blossom =>
      outlined ? Icons.local_florist_outlined : Icons.local_florist,
    VineFoliage.glow => outlined ? Icons.star_outline : Icons.star,
    VineFoliage.leaves ||
    VineFoliage.needles ||
    VineFoliage.none =>
      outlined ? Icons.park_outlined : Icons.park,
  };
}
