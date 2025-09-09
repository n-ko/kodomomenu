import 'package:flutter/material.dart';

class LoadingButton extends StatelessWidget {
  final bool loading;
  final VoidCallback onPressed;

  const LoadingButton(
      {super.key, required this.loading, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: loading ? null : onPressed,
      icon: const Icon(Icons.restaurant_menu),
      label: Text(loading ? '生成中…' : '提案して'),
    );
  }
}
