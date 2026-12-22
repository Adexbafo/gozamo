import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/repositories/mock_repository.dart';
import '../../core/theme/app_theme.dart';

class ClubsPage extends StatefulWidget {
  const ClubsPage({super.key});

  @override
  State<ClubsPage> createState() => _ClubsPageState();
}

class _ClubsPageState extends State<ClubsPage> {
  final repo = MockMatchRepository();
  Club? selected;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return FutureBuilder<List<Club>>(
      future: repo.getClubs(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final clubs = snapshot.data!;
        selected ??= clubs.first;
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Supporters Clubs',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton.filled(
                    onPressed: () => _createClub(context),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Match banter, shared picks, no usernames.',
                style: TextColor(),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 310,
                            child: _ClubList(
                              clubs: clubs,
                              selected: selected!,
                              onSelect: (c) => setState(() => selected = c),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(child: _ClubChat(club: selected!)),
                        ],
                      )
                    : selected == null
                    ? _ClubList(
                        clubs: clubs,
                        selected: clubs.first,
                        onSelect: (c) => setState(() => selected = c),
                      )
                    : _ClubChat(club: selected!),
              ),
            ],
          ),
        );
      },
    );
  }

  void _createClub(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Create Supporters Club',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            const TextField(
              decoration: InputDecoration(
                labelText: 'Club name',
                hintText: 'e.g. East End Gooners',
              ),
            ),
            const SizedBox(height: 12),
            const TextField(
              decoration: InputDecoration(labelText: 'Club / team'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Create club'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TextColor extends TextStyle {
  const TextColor() : super(color: AppTheme.muted);
}

class _ClubList extends StatelessWidget {
  const _ClubList({
    required this.clubs,
    required this.selected,
    required this.onSelect,
  });
  final List<Club> clubs;
  final Club selected;
  final ValueChanged<Club> onSelect;

  @override
  Widget build(BuildContext context) => ListView.separated(
    itemCount: clubs.length,
    separatorBuilder: (_, _) => const SizedBox(height: 8),
    itemBuilder: (_, i) {
      final club = clubs[i];
      final active = selected.id == club.id;
      return Card(
        color: active ? const Color(0xFF173125) : AppTheme.surface,
        child: InkWell(
          onTap: () => onSelect(club),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 23,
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
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${club.members} members',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.muted,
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
  const _ClubChat({required this.club});
  final Club club;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFF26343D))),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Color(club.accent),
                child: Text(
                  club.shortName,
                  style: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w900,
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
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${club.members} members',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {},
                child: Text(club.isJoined ? 'Joined' : 'Join'),
              ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0D151A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF26343D)),
          ),
          child: const Row(
            children: [
              Icon(Icons.push_pin_outlined, size: 17, color: AppTheme.amber),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PINNED PREDiction',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppTheme.amber,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Manchester City vs Arsenal · Club vote: Home 58%',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: const [
              _Message(
                name: 'npub1...a81f',
                time: '18:42',
                text: 'City at home is the value pick. Early join weight is worth it.',
                mine: false,
              ),
              _Message(
                name: 'You',
                time: '18:45',
                text: 'Joined Home · 1,800 sats',
                mine: true,
              ),
              _Message(
                name: 'npub7...c204',
                time: '18:48',
                text: 'I’m taking Draw. Their press has looked shaky lately.',
                mine: false,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Message club',
              suffixIcon: IconButton(
                onPressed: () {},
                icon: const Icon(Icons.send, color: AppTheme.emerald),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({
    required this.name,
    required this.time,
    required this.text,
    required this.mine,
  });
  final String name, time, text;
  final bool mine;

  @override
  Widget build(BuildContext context) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 520),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: mine ? const Color(0xFF173125) : const Color(0xFF111A21),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.emerald,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                time,
                style: const TextStyle(fontSize: 10, color: AppTheme.muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(text),
        ],
      ),
    ),
  );
}
