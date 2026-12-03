import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/vault_ui.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../family/domain/entities/document_permission.dart';
import '../../../family/presentation/controllers/family_controller.dart';
import '../../domain/entities/document_record.dart';

/// Opens a granular per-document Access Management & Sharing sheet where the owner
/// (or authorized co-sharer) can grant, inspect, edit, or revoke individual user
/// permissions by email or from any space member.
Future<void> showManageDocumentAccessSheet({
  required BuildContext context,
  required WidgetRef ref,
  required DocumentRecord document,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ManageDocumentAccessSheet(document: document),
  );
}

class _ManageDocumentAccessSheet extends ConsumerStatefulWidget {
  final DocumentRecord document;

  const _ManageDocumentAccessSheet({required this.document});

  @override
  ConsumerState<_ManageDocumentAccessSheet> createState() =>
      _ManageDocumentAccessSheetState();
}

class _ManageDocumentAccessSheetState
    extends ConsumerState<_ManageDocumentAccessSheet> {
  final _emailController = TextEditingController();
  bool _isLoadingPermissions = true;
  bool _isSubmitting = false;
  List<DocumentPermission> _permissions = [];
  String _accessLevel = 'view'; // 'view', 'download', 'edit'
  int? _expiryDays; // null = Never
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _loadPermissions();
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _loadPermissions() async {
    setState(() => _isLoadingPermissions = true);
    try {
      final familyRepo = ref.read(familyRepositoryProvider);
      final list = await familyRepo.getPermissions(widget.document.documentId);
      if (mounted) {
        setState(() {
          _permissions = list;
          _isLoadingPermissions = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingPermissions = false);
      }
    }
  }

  Future<void> _grantAccess({
    required String email,
    String? knownUid,
    String? knownDisplayName,
  }) async {
    final normalized = email.trim().toLowerCase();
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    if (!emailRegex.hasMatch(normalized)) {
      setState(() {
        _isError = true;
        _statusMessage = 'Please enter a valid recipient email address.';
      });
      return;
    }

    final authProfile = ref.read(authControllerProvider).userProfile;
    final currentUid = authProfile?.uid ?? 'guest-uid';
    final currentEmail = authProfile?.email?.trim().toLowerCase() ?? '';
    if (normalized == currentEmail || knownUid == widget.document.ownerUid) {
      setState(() {
        _isError = true;
        _statusMessage = 'You already own this document.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _statusMessage = null;
      _isError = false;
    });

    try {
      // Resolve recipient UID & display name if available
      final familyState = ref.read(familyControllerProvider);
      final memberMatch = familyState.members.where(
        (m) => m.email.trim().toLowerCase() == normalized,
      );
      String? targetUid = knownUid;
      String? targetName = knownDisplayName;

      if (memberMatch.isNotEmpty) {
        targetUid ??= memberMatch.first.uid;
        targetName ??= memberMatch.first.displayName;
      } else {
        final lookupProfile = await ref
            .read(familyControllerProvider.notifier)
            .lookupUserByEmail(normalized);
        targetUid ??= lookupProfile?.uid ?? 'email-$normalized';
        targetName ??=
            lookupProfile?.effectiveDisplayName ??
            AuthController.deriveDisplayName(normalized);
      }

      final canDownload =
          _accessLevel == 'download' || _accessLevel == 'edit';
      final canEdit = _accessLevel == 'edit';
      final expiresAt = _expiryDays != null
          ? DateTime.now().toUtc().add(Duration(days: _expiryDays!))
          : null;

      await ref.read(shareDocumentUseCaseProvider).execute(
            documentId: widget.document.documentId,
            granterUid: currentUid,
            recipientUid: targetUid,
            familyId: memberMatch.isNotEmpty ? familyState.family?.familyId : null,
            recipientEmail: normalized,
            recipientDisplayName: targetName,
            canView: true,
            canDownload: canDownload,
            canEdit: canEdit,
            canShare: false,
            expiresAt: expiresAt,
          );

      _emailController.clear();
      await _loadPermissions();
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isError = false;
          _statusMessage = 'Access granted to $targetName ($normalized)';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isError = true;
          _statusMessage = e.toString().replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  Future<void> _revokeAccess(DocumentPermission perm) async {
    final authProfile = ref.read(authControllerProvider).userProfile;
    final currentUid = authProfile?.uid ?? 'guest-uid';

    setState(() => _isSubmitting = true);
    try {
      await ref.read(revokeDocumentAccessUseCaseProvider).execute(
            documentId: widget.document.documentId,
            revokerUid: currentUid,
            granteeId: perm.granteeId,
            granteeEmail: perm.granteeEmail,
          );
      await _loadPermissions();
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isError = false;
          _statusMessage =
              'Revoked access for ${perm.granteeDisplayName ?? perm.granteeEmail ?? perm.granteeId}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isError = true;
          _statusMessage = 'Failed to revoke: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final familyState = ref.watch(familyControllerProvider);
    final currentUid =
        ref.watch(authControllerProvider).userProfile?.uid ?? 'guest-uid';
    final spaceMembers = familyState.members
        .where((m) => m.uid != widget.document.ownerUid && m.uid != currentUid)
        .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.55,
      expand: false,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          border: Border(
            top: BorderSide(
              color: isDark ? AppColors.darkOutline : AppColors.lightOutline,
            ),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.standard,
          12,
          AppSpacing.standard,
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.standard,
        ),
        child: ListView(
          controller: scrollController,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: (isDark
                          ? AppColors.darkOutline
                          : AppColors.lightOutline)
                      .withAlpha(200),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceVariant
                        : AppColors.lightSurfaceVariant,
                    borderRadius: AppRadius.smallBorderRadius,
                  ),
                  child: Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 20,
                    color: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Manage Document Access',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        widget.document.decryptedName ?? 'Encrypted Document',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const VaultHairlineDivider(),
            const SizedBox(height: 14),

            // Status Banner
            if (_statusMessage != null) ...[
              VaultSurface(
                backgroundColor:
                    (_isError ? AppColors.lightError : AppColors.lightSuccess)
                        .withAlpha(18),
                borderColor:
                    (_isError ? AppColors.lightError : AppColors.lightSuccess)
                        .withAlpha(65),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      _isError
                          ? Icons.error_outline_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 18,
                      color: _isError
                          ? AppColors.lightError
                          : AppColors.lightSuccess,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusMessage!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: _isError
                              ? (isDark
                                    ? AppColors.darkError
                                    : AppColors.lightError)
                              : (isDark
                                    ? AppColors.darkSuccess
                                    : AppColors.lightSuccess),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            const VaultSectionLabel('SHARE WITH SPECIFIC PERSON'),
            Text(
              'Only users added here can decrypt this file. Other vault files remain private.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'User Email Address',
                hintText: 'e.g. classmate@gmail.com',
                prefixIcon: Icon(Icons.mail_outline_rounded, size: 19),
              ),
            ),

            if (spaceMembers.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Quick select from space members',
                style: theme.textTheme.labelSmall,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: spaceMembers.map((member) {
                  return ActionChip(
                    avatar: CircleAvatar(
                      radius: 10,
                      backgroundColor: theme.colorScheme.secondary.withAlpha(30),
                      child: Text(
                        member.displayName.substring(0, 1).toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    ),
                    label: Text(
                      member.displayName,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: _isSubmitting
                        ? null
                        : () {
                            _emailController.text = member.email;
                          },
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 16),
            const VaultSectionLabel('PERMISSION LEVEL'),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('View Only'),
                  selected: _accessLevel == 'view',
                  onSelected: (_) => setState(() => _accessLevel = 'view'),
                ),
                ChoiceChip(
                  label: const Text('View & Download'),
                  selected: _accessLevel == 'download',
                  onSelected: (_) => setState(() => _accessLevel = 'download'),
                ),
                ChoiceChip(
                  label: const Text('Collaborator (Edit)'),
                  selected: _accessLevel == 'edit',
                  onSelected: (_) => setState(() => _accessLevel = 'edit'),
                ),
              ],
            ),

            const SizedBox(height: 14),
            const VaultSectionLabel('ACCESS EXPIRY'),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Never'),
                  selected: _expiryDays == null,
                  onSelected: (_) => setState(() => _expiryDays = null),
                ),
                ChoiceChip(
                  label: const Text('24 Hours'),
                  selected: _expiryDays == 1,
                  onSelected: (_) => setState(() => _expiryDays = 1),
                ),
                ChoiceChip(
                  label: const Text('7 Days'),
                  selected: _expiryDays == 7,
                  onSelected: (_) => setState(() => _expiryDays = 7),
                ),
                ChoiceChip(
                  label: const Text('30 Days'),
                  selected: _expiryDays == 30,
                  onSelected: (_) => setState(() => _expiryDays = 30),
                ),
              ],
            ),

            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: _isSubmitting
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: isDark
                            ? AppColors.darkBackground
                            : Colors.white,
                      ),
                    )
                  : const Icon(Icons.key_rounded, size: 18),
              label: const Text('Grant Encrypted Access'),
              onPressed: _isSubmitting
                  ? null
                  : () => _grantAccess(email: _emailController.text),
            ),

            const SizedBox(height: 20),
            VaultSectionLabel('PEOPLE WITH ACCESS (${_permissions.length + 1})'),

            VaultSurface(
              child: Column(
                children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceVariant
                            : AppColors.lightSurfaceVariant,
                        borderRadius: AppRadius.smallBorderRadius,
                      ),
                      child: Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                    title: Text(
                      widget.document.ownerUid == currentUid
                          ? 'You (Document Owner)'
                          : 'Document Owner',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Full control • View, Download, Edit & Revoke',
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                    trailing: const VaultPillBadge(
                      label: 'OWNER',
                      color: Color(0xFFB45309),
                    ),
                  ),
                  if (_isLoadingPermissions)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_permissions.isEmpty) ...[
                    const VaultHairlineDivider(indent: 62),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Private — only you have access right now.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ),
                  ] else
                    for (int i = 0; i < _permissions.length; i++) ...[
                      const VaultHairlineDivider(indent: 62),
                      _buildGranteeTile(context, _permissions[i], isDark),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGranteeTile(
    BuildContext context,
    DocumentPermission perm,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final title =
        perm.granteeDisplayName ?? perm.granteeEmail ?? perm.granteeId;
    final levelLabel = perm.canEdit
        ? 'COLLABORATOR'
        : (perm.canDownload ? 'DOWNLOAD' : 'VIEW ONLY');
    final expiryNote = perm.expiresAt == null
        ? ''
        : (perm.isExpired
              ? ' • EXPIRED'
              : ' • Expires in ${perm.expiresAt!.difference(DateTime.now().toUtc()).inDays + 1}d');

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: theme.colorScheme.secondary.withAlpha(24),
        child: Text(
          title.substring(0, 1).toUpperCase(),
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: theme.colorScheme.secondary,
          ),
        ),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        '${perm.granteeEmail ?? perm.granteeId} • $levelLabel$expiryNote',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 11.5,
          color: perm.isExpired
              ? (isDark ? AppColors.darkError : AppColors.lightError)
              : null,
        ),
      ),
      trailing: IconButton(
        icon: Icon(
          Icons.person_remove_outlined,
          color: isDark ? AppColors.darkError : AppColors.lightError,
          size: 19,
        ),
        tooltip: 'Revoke Access',
        onPressed: _isSubmitting ? null : () => _revokeAccess(perm),
      ),
    );
  }
}
