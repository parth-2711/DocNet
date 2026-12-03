import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'controllers/family_controller.dart';

/// Shows the preset-based dialog for creating a new Shared Space.
void showCreateSpaceDialog(BuildContext context, WidgetRef ref) {
  final nameController = TextEditingController(text: 'Study Group');
  String selectedPreset = 'Study Group';

  final presets = <String, Map<String, dynamic>>{
    'Study Group': {
      'icon': Icons.school_outlined,
      'defaultName': 'CS Study Group',
      'subtitle': 'Notes, assignments & exam prep',
    },
    'Work / Team': {
      'icon': Icons.work_outline,
      'defaultName': 'Project Team',
      'subtitle': 'Contracts, resumes & client docs',
    },
    'Family / Home': {
      'icon': Icons.home_outlined,
      'defaultName': 'Home Vault',
      'subtitle': 'IDs, property & medical records',
    },
    'Friends / Club': {
      'icon': Icons.groups_outlined,
      'defaultName': 'Club & Events',
      'subtitle': 'Trips, hostel & shared bills',
    },
  };
  nameController.text = presets[selectedPreset]!['defaultName'] as String;

  showDialog(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text('Create Shared Space'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose a space type for your group:',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: presets.entries.map((entry) {
                  final isSelected = selectedPreset == entry.key;
                  return ChoiceChip(
                    avatar: Icon(entry.value['icon'] as IconData, size: 16),
                    label: Text(entry.key, style: const TextStyle(fontSize: 12)),
                    selected: isSelected,
                    onSelected: (_) {
                      setDialogState(() {
                        selectedPreset = entry.key;
                        nameController.text =
                            entry.value['defaultName'] as String;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Space / Group Name',
                  hintText: 'e.g. CS Study Group, Project Team, Home Vault',
                  helperText: presets[selectedPreset]!['subtitle'] as String,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              if (name.isNotEmpty) {
                Navigator.pop(dialogCtx);
                await ref
                    .read(familyControllerProvider.notifier)
                    .createFamily(name);
                if (context.mounted) {
                  final familyState = ref.read(familyControllerProvider);
                  if (familyState.errorMessage != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Failed to create space: ${familyState.errorMessage}',
                        ),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Shared Space "$name" created successfully!',
                        ),
                      ),
                    );
                  }
                }
              }
            },
            child: const Text('Create Space'),
          ),
        ],
      ),
    ),
  );
}
