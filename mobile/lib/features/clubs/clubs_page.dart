import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';

class ClubsPage extends StatefulWidget {
  const ClubsPage({super.key});

  @override
  State<ClubsPage> createState() => _ClubsPageState();
}

class _ClubsPageState extends State<ClubsPage> {
  final _searchController = TextEditingController();
  final _messageController = TextEditingController();

  List<Club> _clubs = [];
  bool _loaded = false;
  String? _selectedId;
  bool _mobileChatOpen = false;
  String _filter = 'All';
  String _query = '';

  final Map<String, List<ClubMessage>> _messagesByClub = {};

  @override
  void initState() {
    super.initState();
  }

  bool _clubsLoadStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_clubsLoadStarted) return;
    _clubsLoadStarted = true;
    _loadClubs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadClubs() async {
    try {
      final clubs = await AppStateScope.of(context).repository.getClubs();
      if (!mounted) return;
      setState(() {
        _clubs = List<Club>.from(clubs);
        _loaded = true;
        _selectedId ??= _clubs.isNotEmpty ? _clubs.first.id : null;
      });
      for (final c in _clubs) {
        try {
          final messages = await AppStateScope.of(context).repository
              .getClubMessages(c.id);
          if (mounted) {
            setState(() => _messagesByClub[c.id] = messages);
          }
        } catch (_) {
          if (mounted) {
            setState(() => _messagesByClub[c.id] = _defaultMessagesFor(c));
          }
        }
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loaded = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          action: SnackBarAction(label: 'Retry', onPressed: _loadClubs),
        ),
      );
    }
  }

  List<ClubMessage> _defaultMessagesFor(Club club) => [
    ClubMessage(
      sender: 'npub1…a81f',
      time: '18:42',
      text:
          '${club.pinnedFixture.split('·').first.trim()} looks great for early weight. Locking mine before kickoff.',
      mine: false,
    ),
    const ClubMessage(
      sender: 'You',
      time: '18:45',
      text: 'Joined Home · 1,800 sats',
      mine: true,
    ),
    const ClubMessage(
      sender: 'npub7…c204',
      time: '18:48',
      text: 'I’m taking Draw for the higher team weight multiplier.',
      mine: false,
    ),
  ];

  Future<void> _toggleJoin(Club club) async {
    final nextJoined = !club.isJoined;
    try {
      final repo = AppStateScope.of(context).repository;
      if (nextJoined) {
        await repo.joinClub(club.id);
      } else {
        await repo.leaveClub(club.id);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => _toggleJoin(club),
          ),
        ),
      );
      return;
    }
    setState(() {
      _clubs = _clubs.map((c) {
        if (c.id != club.id) return c;
        return c.copyWith(
          isJoined: nextJoined,
          members: (c.members + (nextJoined ? 1 : -1)).clamp(0, 999999),
        );
      }).toList();
    });
  }

  Future<void> _sendMessage(Club club) async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    try {
      final message = await AppStateScope.of(context).repository
          .postClubMessage(club.id, text);
      if (!mounted) return;
      setState(() {
        final list = _messagesByClub.putIfAbsent(club.id, () => []);
        list.add(message);
        _messageController.clear();
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => _sendMessage(club),
          ),
        ),
      );
    }
  }

  List<Club> get _filteredClubs {
    var list = _clubs;
    if (_filter == 'Joined') {
      list = list.where((c) => c.isJoined).toList();
    }
    if (_query.trim().isNotEmpty) {
      final q = _query.trim().toLowerCase();
      list = list
          .where(
            (c) => '${c.name} ${c.teamTag} ${c.shortName}'
                .toLowerCase()
                .contains(q),
          )
          .toList();
    }
    return list;
  }

  Club? get _selectedClub {
    if (_clubs.isEmpty) return null;
    for (final c in _clubs) {
      if (c.id == _selectedId) return c;
    }
    return _clubs.first;
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 820;

    if (!_loaded) {
      return const Center(child: CircularProgressIndicator());
    }

    final filtered = _filteredClubs;
    final joinedCount = _clubs.where((c) => c.isJoined).length;
    final activeClub = _selectedClub;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Supporters Clubs',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              const PrivacyStatusPill(compact: true),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Create supporters club',
                onPressed: () => _createClub(context),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Match banter, shared picks, no usernames.',
            style: TextStyle(color: AppTheme.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          if (wide || !_mobileChatOpen) ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Search clubs or teams',
                      isDense: true,
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  showCheckmark: false,
                  selected: _filter == 'All',
                  onSelected: (_) => setState(() => _filter = 'All'),
                  selectedColor: AppTheme.emerald,
                  label: Text('All (${_clubs.length})'),
                  labelStyle: TextStyle(
                    color: _filter == 'All'
                        ? AppTheme.obsidian
                        : AppTheme.muted,
                    fontWeight: FontWeight.w800,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                ChoiceChip(
                  showCheckmark: false,
                  selected: _filter == 'Joined',
                  onSelected: (_) => setState(() => _filter = 'Joined'),
                  selectedColor: AppTheme.emerald,
                  label: Text('Joined ($joinedCount)'),
                  labelStyle: TextStyle(
                    color: _filter == 'Joined'
                        ? AppTheme.obsidian
                        : AppTheme.muted,
                    fontWeight: FontWeight.w800,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Expanded(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 310,
                        child: filtered.isEmpty
                            ? EmptyStateView(
                                icon: _filter == 'Joined'
                                    ? Icons.groups_outlined
                                    : Icons.search_off_rounded,
                                title: _filter == 'Joined' && _query.isEmpty
                                    ? 'No clubs joined'
                                    : 'No matching clubs',
                                subtitle: _filter == 'Joined' && _query.isEmpty
                                    ? 'Join a supporter club to share picks and banter.'
                                    : 'Try a different team or club name.',
                                actionLabel: 'Show all clubs',
                                onAction: () {
                                  _searchController.clear();
                                  setState(() {
                                    _filter = 'All';
                                    _query = '';
                                  });
                                },
                              )
                            : RefreshIndicator(
                                onRefresh: _loadClubs,
                                child: _ClubList(
                                  clubs: filtered,
                                  selectedId: activeClub?.id,
                                  onSelect: (c) =>
                                      setState(() => _selectedId = c.id),
                                ),
                              ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: activeClub != null
                            ? _ClubChat(
                                club: activeClub,
                                messages: _messagesByClub[activeClub.id] ?? [],
                                messageController: _messageController,
                                onToggleJoin: () => _toggleJoin(activeClub),
                                onSend: () => _sendMessage(activeClub),
                              )
                            : const EmptyStateView(
                                icon: Icons.groups_outlined,
                                title: 'Select a club',
                                subtitle:
                                    'Choose a club to view its chat feed.',
                              ),
                      ),
                    ],
                  )
                : _mobileChatOpen && activeClub != null
                ? _ClubChat(
                    club: activeClub,
                    messages: _messagesByClub[activeClub.id] ?? [],
                    messageController: _messageController,
                    onBack: () => setState(() => _mobileChatOpen = false),
                    onToggleJoin: () => _toggleJoin(activeClub),
                    onSend: () => _sendMessage(activeClub),
                  )
                : filtered.isEmpty
                ? EmptyStateView(
                    icon: _filter == 'Joined'
                        ? Icons.groups_outlined
                        : Icons.search_off_rounded,
                    title: _filter == 'Joined' && _query.isEmpty
                        ? 'No clubs joined yet'
                        : 'No matching clubs',
                    subtitle: _filter == 'Joined' && _query.isEmpty
                        ? 'Join a supporter club to unlock pinned votes and match chat.'
                        : 'Try clearing your search or switching to All clubs.',
                    actionLabel: 'Show all clubs',
                    onAction: () {
                      _searchController.clear();
                      setState(() {
                        _filter = 'All';
                        _query = '';
                      });
                    },
                  )
                : RefreshIndicator(
                    onRefresh: _loadClubs,
                    child: _ClubList(
                      clubs: filtered,
                      selectedId: activeClub?.id,
                      onSelect: (c) => setState(() {
                        _selectedId = c.id;
                        _mobileChatOpen = true;
                      }),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _createClub(BuildContext context) {
    final nameController = TextEditingController();
    final teamController = TextEditingController();
    String? error;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              const Text(
                'Create Supporters Club',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Club name',
                  hintText: 'e.g. East End Gooners',
                  errorText: error,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: teamController,
                decoration: const InputDecoration(
                  labelText: 'Team tag (optional)',
                  hintText: 'e.g. ARS',
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    if (name.length < 3) {
                      setModalState(
                        () => error = 'Enter at least 3 characters.',
                      );
                      return;
                    }
                    final initials = name
                        .split(RegExp(r'\s+'))
                        .where((p) => p.isNotEmpty)
                        .take(2)
                        .map((p) => p[0].toUpperCase())
                        .join();
                    final team = teamController.text.trim().isEmpty
                        ? initials
                        : teamController.text.trim().toUpperCase();
                    final newClub = Club(
                      id: 'c_${DateTime.now().millisecondsSinceEpoch}',
                      name: name,
                      shortName: initials.isEmpty ? 'GZ' : initials,
                      teamTag: team,
                      members: 1,
                      accent: 0xFF35D07F,
                      isJoined: true,
                      pinnedFixture: 'Next weekend fixtures',
                      pinnedSummary:
                          'Share your first match pick with the club.',
                    );
                    setState(() {
                      _clubs = [newClub, ..._clubs];
                      _selectedId = newClub.id;
                      _messagesByClub[newClub.id] = [
                        ClubMessage(
                          sender: 'You',
                          time: formatShortTime(DateTime.now()),
                          text: 'Club created. Drop your picks for matchday!',
                          mine: true,
                        ),
                      ];
                    });
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Created "$name" (prototype)')),
                    );
                  },
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Create club'),
                ),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      nameController.dispose();
      teamController.dispose();
    });
  }
}

class _ClubList extends StatelessWidget {
  const _ClubList({
    required this.clubs,
    required this.selectedId,
    required this.onSelect,
  });
  final List<Club> clubs;
  final String? selectedId;
  final ValueChanged<Club> onSelect;

  @override
  Widget build(BuildContext context) => ListView.separated(
    itemCount: clubs.length,
    separatorBuilder: (_, _) => const SizedBox(height: 8),
    itemBuilder: (_, i) {
      final club = clubs[i];
      final active = selectedId == club.id;
      return Card(
        color: active ? AppTheme.activeTint : AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: active ? AppTheme.emerald : AppTheme.border,
            width: active ? 1.3 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelect(club),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: Color(club.accent),
                  child: Text(
                    club.shortName,
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        club.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${formatInt(club.members)} members · ${club.teamTag}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.muted,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                if (club.isJoined)
                  const Icon(
                    Icons.check_circle,
                    color: AppTheme.emerald,
                    size: 18,
                  )
                else
                  const Icon(
                    Icons.chevron_right,
                    color: AppTheme.muted,
                    size: 18,
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _ClubChat extends StatelessWidget {
  const _ClubChat({
    required this.club,
    required this.messages,
    required this.messageController,
    required this.onToggleJoin,
    required this.onSend,
    this.onBack,
  });

  final Club club;
  final List<ClubMessage> messages;
  final TextEditingController messageController;
  final VoidCallback onToggleJoin;
  final VoidCallback onSend;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppTheme.border)),
          ),
          child: Row(
            children: [
              if (onBack != null) ...[
                IconButton(
                  tooltip: 'Back to clubs',
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 4),
              ],
              CircleAvatar(
                radius: 20,
                backgroundColor: Color(club.accent),
                child: Text(
                  club.shortName,
                  style: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      club.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${formatInt(club.members)} members',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.muted,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
              club.isJoined
                  ? OutlinedButton(
                      onPressed: onToggleJoin,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.emerald,
                        side: const BorderSide(color: AppTheme.activeBorder),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Joined'),
                    )
                  : FilledButton(
                      onPressed: onToggleJoin,
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Join'),
                    ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceDeep,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.push_pin_outlined,
                size: 17,
                color: AppTheme.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PINNED PREDICTION',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 0.7,
                        color: AppTheme.amber,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${club.pinnedFixture} · ${club.pinnedSummary}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: messages.isEmpty
              ? const EmptyStateView(
                  icon: Icons.chat_bubble_outline,
                  title: 'No messages yet',
                  subtitle: 'Start the banter for the next kickoff.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: messages.length,
                  itemBuilder: (_, i) => _MessageBubble(message: messages[i]),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: messageController,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => onSend(),
            decoration: InputDecoration(
              hintText: 'Message ${club.name}',
              suffixIcon: IconButton(
                tooltip: 'Send message',
                onPressed: onSend,
                icon: const Icon(Icons.send_rounded, color: AppTheme.emerald),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final ClubMessage message;

  @override
  Widget build(BuildContext context) => Align(
    alignment: message.mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 520),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: message.mine ? AppTheme.activeTint : AppTheme.slate,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: message.mine ? AppTheme.activeBorder : AppTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message.sender,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.emerald,
                  fontWeight: FontWeight.w800,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                message.time,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppTheme.muted,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            message.text,
            style: const TextStyle(fontFeatures: AppTheme.tabularFigures),
          ),
        ],
      ),
    ),
  );
}
