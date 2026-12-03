import 'package:flutter/material.dart';
import '../../domain/entities/folder_record.dart';

/// Dropdown field allowing the user to pick a target folder during document upload.
class FolderPickerDropdown extends StatelessWidget {
  final List<FolderRecord> folders;
  final String? selectedFolderId;
  final ValueChanged<String?> onChanged;

  const FolderPickerDropdown({
    super.key,
    required this.folders,
    required this.selectedFolderId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final validSelected = folders.any((f) => f.folderId == selectedFolderId)
        ? selectedFolderId
        : null;

    return DropdownButtonFormField<String?>(
      initialValue: validSelected,
      decoration: const InputDecoration(
        labelText: 'Folder (Optional)',
        prefixIcon: Icon(Icons.folder_outlined, size: 20),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('No Folder (Auto-sort by category)'),
        ),
        ...folders.map(
          (folder) => DropdownMenuItem<String?>(
            value: folder.folderId,
            child: Text(
              '${folder.iconEmoji} ${folder.name}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }
}
