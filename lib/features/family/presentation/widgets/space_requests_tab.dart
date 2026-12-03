import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/vault_ui.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../documents/domain/entities/document_request.dart';
import '../../../documents/presentation/controllers/document_request_controller.dart';
import '../../../documents/presentation/controllers/documents_controller.dart';
import '../../domain/entities/family_member.dart';
import '../controllers/family_controller.dart';

/// Document Requests tab inside SpaceDetailScreen.
class SpaceRequestsTab extends ConsumerWidget {
  const SpaceRequestsTab({super.key});

  void _showCreateRequestDialog(
    BuildContext context,
    WidgetRef ref,
    List<FamilyMember> members,
    String familyId,
    String currentUid,
  ) {
    final otherMembers = members.where((m) => m.uid != currentUid).toList();
    if (otherMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No other space members to request from.'),
        ),
      );
      return;
    }

    final titleController = TextEditingController();
    final notesController = TextEditingController();
    var selectedMemberUid = otherMembers.first.uid;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Request Document'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedMemberUid,
                  decoration: const InputDecoration(labelText: 'From Member'),
                  items: otherMembers
                      .map(
                        (m) => DropdownMenuItem(
                          value: m.uid,
                          child: Text(m.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => selectedMemberUid = val);
                  },
                ),
                const SizedBox(height: AppSpacing.standard),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Document Needed',
                    hintText: 'e.g. Semester Transcript, Signed NDA, ID Card',
                  ),
                ),
                const SizedBox(height: AppSpacing.standard),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (Optional)',
                    hintText: 'e.g. Needed for team project or onboarding',
                  ),
                ),
                const SizedBox(height: AppSpacing.compact),
                const Text(
                  'Do not include sensitive identity numbers in requests (REQ-002).',
                  style: TextStyle(fontSize: 11, color: AppColors.lightWarning),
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
                final title = titleController.text.trim();
                if (title.isNotEmpty) {
                  Navigator.pop(dialogCtx);
                  await ref
                      .read(documentRequestControllerProvider.notifier)
                      .createRequest(
                        familyId: familyId,
                        recipientUid: selectedMemberUid,
                        title: title,
                        notes: notesController.text.trim().isEmpty
                            ? null
                            : notesController.text.trim(),
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Document request sent.')),
                    );
                  }
                }
              },
              child: const Text('Send Request'),
            ),
          ],
        ),
      ),
    );
  }

  void _showFulfillDialog(
    BuildContext context,
    WidgetRef ref,
    DocumentRequest req,
  ) {
    Uint8List? pickedFileBytes;
    String fileName = '${req.title.replaceAll(' ', '_')}.pdf';
    final noteController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('Fulfill: ${req.title}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Select a document from your device to encrypt and fulfill this request.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: AppSpacing.standard),
                OutlinedButton.icon(
                  icon: const Icon(Icons.attach_file),
                  label: Text(
                    pickedFileBytes != null
                        ? 'Selected: $fileName'
                        : 'Pick File from Device (PDF / Image)',
                  ),
                  onPressed: () async {
                    try {
                      final result = await FilePicker.platform.pickFiles(
                        type: FileType.custom,
                        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
                        withData: true,
                      );
                      if (result != null && result.files.isNotEmpty) {
                        final file = result.files.single;
                        Uint8List? bytes = file.bytes;
                        if (bytes == null && file.path != null) {
                          bytes = await File(file.path!).readAsBytes();
                        }
                        if (bytes != null) {
                          setState(() {
                            pickedFileBytes = bytes;
                            fileName = file.name;
                          });
                        }
                      }
                    } catch (_) {}
                  },
                ),
                const SizedBox(height: AppSpacing.standard),
                TextField(
                  controller: noteController,
                  decoration: const InputDecoration(
                    labelText: 'Fulfillment Note (Optional)',
                    hintText: 'e.g. Attached certified copy',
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
                Navigator.pop(dialogCtx);

                final bytes =
                    pickedFileBytes ??
                    utf8.encode('Encrypted fulfillment for ${req.title}');
                final uploadResult = await ref
                    .read(documentsControllerProvider.notifier)
                    .uploadDocument(
                      fileBytes: bytes,
                      fileName: fileName,
                      category: 'Shared',
                      description: noteController.text.trim().isEmpty
                          ? 'Fulfilled request: ${req.title}'
                          : noteController.text.trim(),
                    );

                await ref
                    .read(documentRequestControllerProvider.notifier)
                    .fulfillRequest(
                      requestId: req.requestId,
                      documentId: uploadResult.document.documentId,
                    );

                final shareUseCase = ref.read(shareDocumentUseCaseProvider);
                final authState = ref.read(authControllerProvider);
                final granterUid = authState.userProfile?.uid ?? 'guest-uid';

                await shareUseCase.execute(
                  documentId: uploadResult.document.documentId,
                  granterUid: granterUid,
                  recipientUid: req.requesterUid,
                  familyId: req.familyId,
                  canView: true,
                  canDownload: true,
                );

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Document encrypted and request fulfilled!',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Encrypt & Send'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(familyControllerProvider);
    final requestState = ref.watch(documentRequestControllerProvider);
    final currentUid =
        ref.watch(familyControllerProvider.notifier).currentUserUid;
    final space = state.family;

    if (space == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(familyControllerProvider.notifier).loadFamily(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.standard),
        children: [
          VaultSurface(
            padding: const EdgeInsets.all(AppSpacing.standard),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Document Requests (${requestState.incomingRequests.length})',
                        style: theme.textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Request Document'),
                      onPressed: () => _showCreateRequestDialog(
                        context,
                        ref,
                        state.members,
                        space.familyId,
                        currentUid,
                      ),
                    ),
                  ],
                ),
                if (requestState.incomingRequests.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        Icon(
                          Icons.assignment_outlined,
                          size: 36,
                          color: theme.colorScheme.secondary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No pending document requests',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Request a document from a space member when needed.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  for (
                    int index = 0;
                    index < requestState.incomingRequests.length;
                    index++
                  ) ...[
                    if (index > 0) const VaultHairlineDivider(indent: 52),
                    Builder(
                      builder: (context) {
                        final req = requestState.incomingRequests[index];
                        final isPending =
                            req.status == DocumentRequestStatus.pending;

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkSurfaceVariant
                                  : AppColors.lightSurfaceVariant,
                              borderRadius: AppRadius.smallBorderRadius,
                            ),
                            child: Icon(
                              Icons.description_outlined,
                              color: theme.colorScheme.secondary,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            req.title,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            req.notes != null
                                ? '${req.notes} • ${req.status.name.toUpperCase()}'
                                : 'Status: ${req.status.name.toUpperCase()}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                            ),
                          ),
                          trailing: isPending
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton(
                                      onPressed: () {
                                        ref
                                            .read(
                                              documentRequestControllerProvider
                                                  .notifier,
                                            )
                                            .declineRequest(req.requestId);
                                      },
                                      child: const Text('Decline'),
                                    ),
                                    const SizedBox(width: 4),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        minimumSize: const Size(56, 32),
                                      ),
                                      onPressed: () =>
                                          _showFulfillDialog(context, ref, req),
                                      child: const Text(
                                        'Fulfill',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                )
                              : null,
                        );
                      },
                    ),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
