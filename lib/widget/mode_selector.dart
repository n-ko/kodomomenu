import 'package:flutter/material.dart';
import 'package:kodomo_menu/screen/homepage.dart';

class ModeSelector extends StatelessWidget {
  final Mode mode;
  final ValueChanged<Mode> onModeChanged;

  const ModeSelector({
    super.key,
    required this.mode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<Mode>(
      segments: const [
        ButtonSegment(
            value: Mode.cook, label: Text('つくる'), icon: Icon(Icons.kitchen)),
        ButtonSegment(
            value: Mode.buy,
            label: Text('つくらない'),
            icon: Icon(Icons.shopping_cart)),
      ],
      selected: {mode},
      onSelectionChanged: (newSelection) {
        if (newSelection.isNotEmpty) {
          onModeChanged(newSelection.first);
        }
      },
    );
  }
}
