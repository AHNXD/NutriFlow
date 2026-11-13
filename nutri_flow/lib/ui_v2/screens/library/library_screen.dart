import 'package:flutter/material.dart';

// Stage-4 placeholder; replaced by the real screen.
enum LibraryKind { recipes, drinks, supplements, tips, messages, foodLists }

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key, required this.kind});
  final LibraryKind kind;
  @override
  Widget build(BuildContext context) => const Scaffold();
}
