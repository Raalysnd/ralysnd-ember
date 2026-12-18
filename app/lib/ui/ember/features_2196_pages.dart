/// Build 2196 surfaces: usage ranking by node (#3), the
/// outbound-quality dashboard (#6) and the import
/// quarantine warnings (#2). Each is reached from the
/// build-2196 settings panel and gated by its own
/// DEFAULT-OFF toggle there. App/domain usage and core
/// memory are NOT shown: neither is recorded anywhere
/// (privacy law / no sampler) — see
/// build2196-features.md; these pages show only data the
/// app already keeps.
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../xray/features_2196.dart';
import '../../xray/xray_controller.dart';
import '../format.dart';
import 'ember_theme.dart';
import 'map_widgets.dart';
import '../../l10n/engine_message_localizer.dart';

/// Build 2205 (scan 61): ranking/quality pages build rows
/// lazily — they used to construct a widget per profile
/// (thousands with big subscriptions) in one ListView
/// children list on every controller tick.
Widget _lazyShell({
  required String title,
  required int itemCount,
  required Widget Function(BuildContext, int) itemBuilder,
}) {
  return Builder(
    builder: (context) => Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Ember.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Ember.text,
        centerTitle: true,
        title: Text(
          localizeEngineMessage(AppLocalizations.of(context), (title)),
          style: Ember.heading.copyWith(fontSize: Ember.fontHeadline),
        ),
      ),
      body: EmberBackground(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 110, 16, 24),
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        ),
      ),
    ),
  );
}

Widget _empty(String text) => Builder(
  builder: (context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      localizeEngineMessage(AppLocalizations.of(context), (text)),
      style: Ember.caption,
    ),
  ),
);

// ------------------------------------------------------------------
// #3 — usage ranking by node
// ------------------------------------------------------------------

class UsageRankingPage2196 extends StatefulWidget {
  const UsageRankingPage2196({super.key, required this.xray});
  final XrayController xray;

  @override
  State<UsageRankingPage2196> createState() => _UsageRankingPage2196State();
}

class _UsageRankingPage2196State extends State<UsageRankingPage2196> {
  UsageWindow _window = UsageWindow.allTime;

  // Round-2 (NEW-5): memoized ranking — the page
  // rebuilds on every controller notify (2 s poll while
  // open) and re-sorted every profile each time. The
  // key carries the store version, the window, the
  // traffic store identity, the current hour (bounded
  // windows slide) and a fingerprint of the totals.
  List<UsageRank>? _ranksCache;
  Object? _ranksKey;

  List<UsageRank> _ranks() {
    final xray = widget.xray;
    var totalsHash = xray.profiles.length;
    for (final p in xray.profiles) {
      // Round-3 (NEW-5): the display name rides the
      // hash — an in-place rename must not leave the
      // old name ranked until a list mutation.
      totalsHash = Object.hash(
        totalsHash,
        p.totalUpBytes,
        p.totalDownBytes,
        p.displayName,
      );
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final key = (
      xray.profilesVersion,
      _window,
      identityHashCode(xray.trafficHistory),
      nowMs ~/ 3600000,
      totalsHash,
    );
    if (_ranksCache != null && _ranksKey == key) return _ranksCache!;
    _ranksKey = key;
    return _ranksCache = usageRanking(
      xray.profiles,
      window: _window,
      nowMs: nowMs,
      bucketsOf: xray.trafficHistory?.bucketsFor,
    );
  }

  @override
  void initState() {
    super.initState();
    // Bounded windows read the traffic-history buckets;
    // load the store so recorded hours are visible.
    widget.xray.loadTrafficHistory().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.xray,
      builder: (context, _) {
        final ranks = _ranks();
        return _lazyShell(
          title: l.ember2196UsageRanking,
          itemCount: ranks.isEmpty ? 2 : ranks.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Wrap(
                spacing: 8,
                children: [
                  for (final w in UsageWindow.values)
                    ChoiceChip(
                      label: Text(switch (w) {
                        UsageWindow.day => l.ember2196WindowDay,
                        UsageWindow.week => l.ember2196WindowWeek,
                        UsageWindow.month => l.ember2196WindowMonth,
                        UsageWindow.allTime => l.ember2196WindowAllTime,
                      }),
                      selected: _window == w,
                      onSelected: (_) => setState(() => _window = w),
                    ),
                ],
              );
            }
            if (i == 1) {
              return ranks.isEmpty
                  ? _empty(
                      _window == UsageWindow.allTime
                          ? l.ember2196NoUsageYet
                          : l.ember2196NoUsageInWindow,
                    )
                  : Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 6),
                      child: Text(
                        localizeEngineMessage(
                          AppLocalizations.of(context),
                          (l.ember2196UsageRanking.toUpperCase()),
                        ),
                        style: Ember.microLabelOrange,
                      ),
                    );
            }
            final r = ranks[i - 2];
            return MapSettingRow(
              label: r.profile.displayName,
              subtitle: l.ember2196UsageRankingTraffic(
                formatBytes(r.totalBytes),
                formatBytes(r.upBytes),
                formatBytes(r.downBytes),
              ),
              trailing: MapValueChip(
                text: localizeEngineMessage(
                  AppLocalizations.of(context),
                  ('${(r.share * 100).toStringAsFixed(1)}%'),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ------------------------------------------------------------------
// #6 — outbound quality dashboard
// ------------------------------------------------------------------

class OutboundQualityPage2196 extends StatefulWidget {
  const OutboundQualityPage2196({super.key, required this.xray});
  final XrayController xray;

  @override
  State<OutboundQualityPage2196> createState() =>
      _OutboundQualityPage2196State();
}

class _OutboundQualityPage2196State extends State<OutboundQualityPage2196> {
  // Round-2 (NEW-5): memoized ranking on the store +
  // delay-history versions; the outcomes map rebuild and
  // the sort no longer run on every poll tick.
  List<OutboundQuality>? _rowsCache;
  Object? _rowsKey;

  List<OutboundQuality> _rows() {
    final xray = widget.xray;
    // Round-3 (NEW-5): in-place renames are invisible
    // to the store/delay versions — hash the display
    // names once per build so a renamed row is not
    // stale until the next list mutation.
    var namesHash = xray.profiles.length;
    for (final p in xray.profiles) {
      namesHash = Object.hash(namesHash, p.id, p.displayName);
    }
    final key = (xray.profilesVersion, xray.delayHistoryVersion, namesHash);
    if (_rowsCache != null && _rowsKey == key) return _rowsCache!;
    _rowsKey = key;
    return _rowsCache = outboundQualityRanking(
      xray.profiles,
      xray.delayOutcomesByProfile2196(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final xray = widget.xray;
    return ListenableBuilder(
      listenable: xray,
      builder: (context, _) {
        final rows = _rows();
        return _lazyShell(
          title: l.ember2196OutboundQuality,
          itemCount: rows.isEmpty ? 1 : rows.length + 1,
          itemBuilder: (context, i) {
            if (rows.isEmpty) return _empty(l.ember2196NoQualityYet);
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  localizeEngineMessage(
                    AppLocalizations.of(context),
                    (l.ember2196OutboundQuality.toUpperCase()),
                  ),
                  style: Ember.microLabelOrange,
                ),
              );
            }
            final q = rows[i - 1];
            return MapSettingRow(
              label: q.profile.displayName,
              subtitle: l.ember2196QualityLine(
                q.tests.toString(),
                q.meanMs?.toString() ?? '—',
                q.bestMs?.toString() ?? '—',
                q.worstMs?.toString() ?? '—',
                q.jitterMs?.toString() ?? '—',
              ),
              trailing: MapValueChip(
                text: localizeEngineMessage(
                  AppLocalizations.of(context),
                  (q.successRate == null
                      ? '—'
                      : '${(q.successRate! * 100).round()}%'),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ------------------------------------------------------------------
// #2 — import quarantine warnings
// ------------------------------------------------------------------

class ImportQuarantinePage2196 extends StatelessWidget {
  const ImportQuarantinePage2196({super.key, required this.xray});
  final XrayController xray;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: xray,
      builder: (context, _) {
        final warned = [
          for (final sub in xray.subscriptions)
            if (sub.lastImportWarning.isNotEmpty) sub,
        ];
        final cut = xray.quarantinedProfiles;
        final items = <Widget Function()>[
          if (warned.isEmpty && cut.isEmpty)
            () => _empty(l.ember2196NothingSetAside),
          if (warned.isNotEmpty) ...[
            () => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                localizeEngineMessage(
                  AppLocalizations.of(context),
                  (l.ember2196ImportQuarantine.toUpperCase()),
                ),
                style: Ember.microLabelOrange,
              ),
            ),
            for (final sub in warned)
              () => MapSettingRow(
                label: sub.name.isEmpty ? l.ember2196Subscription : sub.name,
                subtitle: sub.lastImportWarning,
                trailing: const SizedBox.shrink(),
              ),
          ],
          if (cut.isNotEmpty) ...[
            () => Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: Text(
                localizeEngineMessage(
                  AppLocalizations.of(context),
                  (l.emberLabelQuarantine.toUpperCase()),
                ),
                style: Ember.microLabelOrange,
              ),
            ),
            for (final p in cut)
              () => MapSettingRow(
                label: p.displayName,
                subtitle: p.quarantineReason,
                trailing: const SizedBox.shrink(),
              ),
          ],
        ];
        return _lazyShell(
          title: l.ember2196ImportQuarantine,
          itemCount: items.length,
          itemBuilder: (context, i) => items[i](),
        );
      },
    );
  }
}
