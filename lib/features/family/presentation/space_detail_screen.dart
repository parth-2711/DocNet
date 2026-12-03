import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../documents/presentation/controllers/documents_controller.dart';
import '../domain/entities/family_member.dart';
import 'controllers/family_controller.dart';
import 'widgets/invite_member_sheet.dart';
import 'widgets/space_avatar.dart';
import 'widgets/space_documents_tab.dart';
import 'widgets/space_members_tab.dart';
import 'widgets/space_requests_tab.dart';

/// WhatsApp-style group detail screen with 3 tabs: Members, Documents, Requests.
class SpaceDetailScreen extends ConsumerStatefulWidget {
  final String spaceId;

  const SpaceDetailScreen({super.key, required this.spaceId});

  @override
  ConsumerState<SpaceDetailScreen> createState() => _SpaceDetailScreenState();
}

class _SpaceDetailScreenState extends ConsumerState<SpaceDetailScreen> {
  @override
  void initState() {
    super.initState();
    _syncSelectedSpace();
  }

  @override
  void didUpdateWidget(covariant SpaceDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spaceId != widget.spaceId) {
      _syncSelectedSpace();
    }
  }

  void _syncSelectedSpace() {
    Future.microtask(() {
      if (!mounted) return;
      final state = ref.read(familyControllerProvider);
      if (state.family?.familyId != widget.spaceId) {
        ref.read(familyControllerProvider.notifier).switchSpace(widget.spaceId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(familyControllerProvider);
    final currentUid =
        ref.watch(familyControllerProvider.notifier).currentUserUid;

    final space = state.family?.familyId == widget.spaceId
        ? state.family
        : state.spaces.where((s) => s.familyId == widget.spaceId).firstOrNull;

    final currentMember = state.members
        .where((m) => m.uid == currentUid)
        .firstOrNull;
    final isOwner =
        space?.ownerUid == currentUid || currentMember?.role == FamilyRole.owner;
    final roleLabel = (currentMember?.role ??
            (space?.ownerUid == currentUid
                ? FamilyRole.owner
                : FamilyRole.member))
        .name
        .toUpperCase();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                context.go('/family');
              }
            },
          ),
          titleSpacing: 0,
          title: Row(
            children: [
              SpaceAvatar(name: space?.name ?? 'Space', size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      space?.name ?? 'Shared Space',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${state.members.length} ${state.members.length == 1 ? 'Member' : 'Members'} • $roleLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            PopupMenuButton<String>(
              onSelected: (value) async {
                switch (value) {
                  case 'invite':
                    showInviteMemberSheet(context, ref);
                    break;
                  case 'refresh':
                    await ref
                        .read(familyControllerProvider.notifier)
                        .loadFamily();
                    break;
                  case 'leave':
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Leave Shared Space?'),
                        content: Text(
                          'Are you sure you want to leave "${space?.name ?? 'this space'}"? You will lose access to shared documents.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Leave'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await ref
                          .read(familyControllerProvider.notifier)
                          .leaveFamily();
                      await ref
                          .read(documentsControllerProvider.notifier)
                          .loadDocuments();
                      if (context.mounted) {
                        context.go('/family');
                      }
                    }
                    break;
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'invite',
                  child: ListTile(
                    leading: Icon(Icons.person_add_outlined),
                    title: Text('Invite Member'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                ),
                const PopupMenuItem(
                  value: 'refresh',
                  child: ListTile(
                    leading: Icon(Icons.refresh_rounded),
                    title: Text('Refresh'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                ),
                if (!isOwner)
                  const PopupMenuItem(
                    value: 'leave',
                    child: ListTile(
                      leading: Icon(Icons.exit_to_app_rounded),
                      title: Text('Leave Space'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                  ),
              ],
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Members'),
              Tab(text: 'Documents'),
              Tab(text: 'Requests'),
            ],
          ),
        ),
        body: state.isLoading && space == null
            ? const Center(child: CircularProgressIndicator())
            : const TabBarView(
                children: [
                  SpaceMembersTab(),
                  SpaceDocumentsTab(),
                  SpaceRequestsTab(),
                ],
              ),
      ),
    );
  }
}
