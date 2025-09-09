import 'package:flutter/material.dart';

class ResultCard extends StatelessWidget {
  final String result;

  const ResultCard({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SelectableText(result),
      ),
    );
  }
}
