import 'package:flutter/material.dart';
import 'spaces_list_screen.dart';

/// Spaces tab entrypoint — delegates to the WhatsApp-style [SpacesListScreen].
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SpacesListScreen();
  }
}
