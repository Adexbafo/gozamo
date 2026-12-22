import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/repositories/mock_repository.dart';
import '../../core/theme/app_theme.dart';

class MatchesPage extends StatefulWidget {
  const MatchesPage({super.key});

  @override
  State<MatchesPage> createState() => _MatchesPageState();
}

class _MatchesPageState extends State<MatchesPage> {
  final repo = MockMatchRepository();
  String tab = 'Upcoming';
  String query = '';

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return FutureBuilder<List<MatchFixture>>(
      future: repo.getMatches(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Unable to load fixtures'));
        }
        var matches = snapshot.data ?? [];
        if (tab == 'Live') {
          matches = matches.where((m) => m.status == MatchStatus.live).toList();
        }
        if (tab == 'Settled') {
          matches = matches
              .where((m) => m.status == MatchStatus.settled)
              .toList();
        }
        if (tab == 'Upcoming') {
          matches = matches
              .where((m) => m.status == MatchStatus.upcoming)
              .toList();
        }
        if (query.isNotEmpty) {
          matches = matches
              .where(
                (m) => '${m.home} ${m.away} ${m.league}'.toLowerCase().contains(
                  query.toLowerCase(),
                ),
              )
              .toList();
        }

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Matches',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF17251F),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFF315744)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              size: 16,
                              color: AppTheme.emerald,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Nostr + Tor',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.emerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    onChanged: (value) => setState(() => query = value),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search teams or leagues',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: ['Upcoming', 'Live', 'Settled']
                          .map(
                            (label) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(label),
                                selected: tab == label,
                                onSelected: (_) => setState(() => tab = label),
                                selectedColor: AppTheme.emerald,
                                labelStyle: TextStyle(
                                  color: tab == label
                                      ? AppTheme.obsidian
                                      : AppTheme.muted,
                                  fontWeight: FontWeight.w700,
                                ),
                                side: BorderSide(
                                  color: tab == label
                                      ? AppTheme.emerald
                                      : const Color(0xFF26343D),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
            if (matches.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sports_soccer_outlined,
                        size: 48,
                        color: AppTheme.muted,
                      ),
                      SizedBox(height: 12),
                      Text('No fixtures found'),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: wide ? 420 : 700,
                    mainAxisExtent: 178,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _FixtureCard(
                      match: matches[i],
                      onTap: () => _openMatch(context, matches[i]),
                    ),
                    childCount: matches.length,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  void _openMatch(BuildContext context, MatchFixture match) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.slate,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MatchPredictionSheet(match: match),
    );
  }
}

class _FixtureCard extends StatelessWidget {
  const _FixtureCard({required this.match, required this.onTap});
  final MatchFixture match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final live = match.status == MatchStatus.live;
    final settled = match.status == MatchStatus.settled;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (live) const _StatusDot(),
                  Text(
                    match.league.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      letterSpacing: 0.8,
                      color: AppTheme.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    match.kickoff,
                    style: TextStyle(
                      fontSize: 12,
                      color: live ? AppTheme.amber : AppTheme.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: _Team(code: match.homeCode, name: match.home),
                  ),
                  Column(
                    children: [
                      Text(
                        match.score ?? '—',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (live)
                        Text(
                          "${match.liveMinute}'",
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.amber,
                          ),
                        ),
                    ],
                  ),
                  Expanded(
                    child: _Team(
                      code: match.awayCode,
                      name: match.away,
                      right: true,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                children: [
                  _Pill(
                    icon: Icons.trending_up,
                    text: '${match.weight.toStringAsFixed(2)}× weight',
                  ),
                  const SizedBox(width: 8),
                  _Pill(
                    icon: Icons.people_outline,
                    text: '${match.predictionCount} picks',
                  ),
                  const Spacer(),
                  if (!settled)
                    const Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: AppTheme.muted,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Team extends StatelessWidget {
  const _Team({required this.code, required this.name, this.right = false});
  final String code, name;
  final bool right;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: right
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: [
        if (!right) _Badge(code: code),
        if (!right) const SizedBox(width: 8),
        Flexible(
          child: Text(
            name,
            textAlign: right ? TextAlign.right : TextAlign.left,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        if (right) const SizedBox(width: 8),
        if (right) _Badge(code: code),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.code});
  final String code;
  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 20,
    backgroundColor: const Color(0xFF26343D),
    child: Text(
      code,
      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFF0D151A),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppTheme.muted),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            color: AppTheme.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _StatusDot extends StatelessWidget {
  const _StatusDot();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(right: 6),
    child: DecoratedBox(
      decoration: BoxDecoration(color: AppTheme.amber, shape: BoxShape.circle),
      child: SizedBox(width: 7, height: 7),
    ),
  );
}

class MatchPredictionSheet extends StatefulWidget {
  const MatchPredictionSheet({super.key, required this.match});
  final MatchFixture match;

  @override
  State<MatchPredictionSheet> createState() => _MatchPredictionSheetState();
}

class _MatchPredictionSheetState extends State<MatchPredictionSheet> {
  PredictionSide side = PredictionSide.home;
  int sats = 2400;
  bool xmr = false;

  @override
  Widget build(BuildContext context) {
    final fee = (sats * 0.07).round();
    sats = sats.clamp(widget.match.minSats, widget.match.maxSats);
    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      expand: false,
      builder: (_, controller) => SingleChildScrollView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.muted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.match.league,
              style: const TextStyle(color: AppTheme.muted),
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.match.home} vs ${widget.match.away}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _Pill(
                  icon: Icons.trending_up,
                  text:
                      '${widget.match.weight.toStringAsFixed(2)}× match weight',
                ),
                const SizedBox(width: 8),
                const _Pill(icon: Icons.bolt, text: '+12% early bird'),
              ],
            ),
            const SizedBox(height: 22),
            const Text(
              'Your prediction',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _Choice(
                  'Home',
                  PredictionSide.home,
                  side == PredictionSide.home,
                  () => setState(() => side = PredictionSide.home),
                ),
                _Choice(
                  'Draw',
                  PredictionSide.draw,
                  side == PredictionSide.draw,
                  () => setState(() => side = PredictionSide.draw),
                ),
                _Choice(
                  'Away',
                  PredictionSide.away,
                  side == PredictionSide.away,
                  () => setState(() => side = PredictionSide.away),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Prediction pool',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Sats')),
                    ButtonSegment(value: true, label: Text('XMR')),
                  ],
                  selected: {xmr},
                  onSelectionChanged: (v) => setState(() => xmr = v.first),
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              xmr ? '${(sats / 2.9e6).toStringAsFixed(6)} XMR' : '$sats sats',
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Slider(
              value: sats.toDouble(),
              min: widget.match.minSats.toDouble(),
              max: widget.match.maxSats.toDouble(),
              divisions: ((widget.match.maxSats - widget.match.minSats) ~/ 100),
              onChanged: (v) => setState(() => sats = v.round()),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${widget.match.minSats} min',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                ),
                Text(
                  '${widget.match.maxSats} max',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0D151A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF26343D)),
              ),
              child: Column(
                children: [
                  _BreakdownRow('Pool stake', '$sats sats'),
                  _BreakdownRow('Maintenance fee (7%)', '-$fee sats'),
                  const Divider(height: 20),
                  const _BreakdownRow('Est. entry weight', '1.24×'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Prediction confirmed (prototype)'),
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Confirm prediction'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice(this.label, this.side, this.selected, this.onTap);
  final String label;
  final PredictionSide side;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: EdgeInsets.only(right: side == PredictionSide.away ? 0 : 8),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          backgroundColor: selected ? const Color(0xFF173125) : null,
          side: BorderSide(
            color: selected ? AppTheme.emerald : const Color(0xFF26343D),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppTheme.emerald : AppTheme.muted,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ),
  );
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: AppTheme.muted)),
        ),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}
