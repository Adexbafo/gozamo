import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import 'prediction_sheet.dart';

class MatchesPage extends StatefulWidget {
  const MatchesPage({super.key});

  @override
  State<MatchesPage> createState() => _MatchesPageState();
}

class _MatchesPageState extends State<MatchesPage> {
  Future<List<MatchFixture>>? _fixturesFuture;
  final _searchController = TextEditingController();
  String _tab = 'Upcoming';
  String _query = '';

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fixturesFuture ??= AppStateScope.of(context).repository.getMatches();
  }

  Future<void> _retry() async {
    final future = AppStateScope.of(context).repository.getMatches();
    setState(() {
      _fixturesFuture = future;
    });
    await future;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _searchController.clear();
      _tab = 'All';
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return FutureBuilder<List<MatchFixture>>(
      future: _fixturesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return EmptyStateView(
            icon: Icons.error_outline,
            title: 'Unable to load fixtures',
            subtitle: 'Check your relay connection and try again.',
            actionLabel: 'Retry',
            onAction: _retry,
          );
        }
        final allMatches = snapshot.data ?? [];
        var matches = allMatches;
        if (_tab == 'Live') {
          matches = matches.where((m) => m.status == MatchStatus.live).toList();
        } else if (_tab == 'Settled') {
          matches = matches
              .where((m) => m.status == MatchStatus.settled)
              .toList();
        } else if (_tab == 'Upcoming') {
          matches = matches
              .where((m) => m.status == MatchStatus.upcoming)
              .toList();
        }
        if (_query.trim().isNotEmpty) {
          final q = _query.trim().toLowerCase();
          matches = matches
              .where(
                (m) =>
                    '${m.home} ${m.away} ${m.homeCode} ${m.awayCode} ${m.league}'
                        .toLowerCase()
                        .contains(q),
              )
              .toList();
        }

        int countFor(String tab) {
          if (tab == 'All') return allMatches.length;
          return allMatches.where((m) {
            return switch (tab) {
              'Live' => m.status == MatchStatus.live,
              'Settled' => m.status == MatchStatus.settled,
              _ => m.status == MatchStatus.upcoming,
            };
          }).length;
        }

        return RefreshIndicator(
          onRefresh: _retry,
          child: CustomScrollView(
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
                        const SizedBox(width: 8),
                        const PrivacyStatusPill(),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Search teams or leagues',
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
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: ['Upcoming', 'Live', 'Settled', 'All'].map((
                          label,
                        ) {
                          final selected = _tab == label;
                          final count = countFor(label);
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              showCheckmark: false,
                              label: Text('$label ($count)'),
                              selected: selected,
                              onSelected: (_) => setState(() => _tab = label),
                              selectedColor: AppTheme.emerald,
                              labelStyle: TextStyle(
                                color: selected
                                    ? AppTheme.obsidian
                                    : AppTheme.muted,
                                fontWeight: FontWeight.w800,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                              side: BorderSide(
                                color: selected
                                    ? AppTheme.emerald
                                    : AppTheme.border,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              if (matches.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyStateView(
                    icon: Icons.sports_soccer_outlined,
                    title: 'No matching fixtures',
                    subtitle: _query.trim().isNotEmpty
                        ? 'No fixtures matched "${_query.trim()}" in $_tab.'
                        : 'There are no $_tab fixtures right now.',
                    actionLabel: 'Show all fixtures',
                    onAction: _clearFilters,
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: wide ? 440 : 720,
                      mainAxisExtent: 194,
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
          ),
        );
      },
    );
  }

  void _openMatch(BuildContext context, MatchFixture match) {
    showModalBottomSheet<void>(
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
                  Flexible(
                    child: Text(
                      match.league.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 0.8,
                        color: AppTheme.muted,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    match.kickoff,
                    style: TextStyle(
                      fontSize: 12,
                      color: live ? AppTheme.amber : AppTheme.muted,
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppTheme.tabularFigures,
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
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      children: [
                        Text(
                          match.score ?? 'vs',
                          style: TextStyle(
                            fontSize: match.score != null ? 20 : 14,
                            fontWeight: FontWeight.w900,
                            color: match.score != null
                                ? const Color(0xFFF2F7F5)
                                : AppTheme.muted,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                        if (live && match.liveMinute != null)
                          Text(
                            "${match.liveMinute}'",
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.amber,
                              fontWeight: FontWeight.w800,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          )
                        else if (!settled && match.countdown != null)
                          Text(
                            match.countdown!,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppTheme.emerald,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                      ],
                    ),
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
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        MetricPill(
                          icon: Icons.trending_up,
                          text: '${formatMultiplier(match.weight)} wt',
                        ),
                        MetricPill(
                          icon: Icons.people_outline,
                          text: formatInt(match.predictionCount),
                        ),
                        if (settled && match.winningSide != null)
                          MetricPill(
                            icon: Icons.check_circle_outline,
                            text: '${match.winningSide!.label} won',
                            color: AppTheme.emerald,
                            background: AppTheme.activeTint,
                          )
                        else if (match.effectiveEarlyBonusPct > 0)
                          MetricPill(
                            icon: Icons.bolt,
                            text: formatPercent(
                              match.effectiveEarlyBonusPct,
                              signed: true,
                            ),
                            color: AppTheme.emerald,
                            background: AppTheme.activeTint,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    settled ? Icons.info_outline : Icons.arrow_forward_ios,
                    size: settled ? 16 : 14,
                    color: settled ? AppTheme.muted : AppTheme.emerald,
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
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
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
    radius: 18,
    backgroundColor: AppTheme.border,
    child: Text(
      code,
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w900,
        color: Color(0xFFF2F7F5),
      ),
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
