// The "keep only the fastest N" confirmation sheet (build 2076,
// feature queue #6): prune a group — or the servers list's
// visible configs — to its fastest N by stored delay, in the
// Map Control sheet language of the 2061 sandbox verdict sheet
// (surface + 26 px top radius, Ember.heading title, GlassCard
// rows, EmberButton primary action, plain-words warning). Never
// a bare Material dialog. The plan is computed pure before
// anything is deleted, so the sheet states exact counts first;
// Confirm deletes only the plan's removed profiles.

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';
import 'ember_format.dart';
import 'ember_theme.dart';
import '../../l10n/engine_message_localizer.dart';

/// Shows the keep-fastest sheet for [scope] (the group or the
/// visible list the Test All just covered) and returns how many
/// profiles were removed, or null when nothing was pruned.
/// [onRunTestAll] starts a Test All over the same scope when the
/// sheet finds no results to rank yet.
Future<int?> showFastestPruneSheet(
  BuildContext context, {
  required XrayController xray,
  required List<Profile> scope,
  required String scopeName,
  String? restoreNote,
  Future<void> Function()? onRunTestAll,
}) {
  return showModalBottomSheet<int>(
    context: context,
    // Build 2074 (audit item 16): scroll-controlled, with a
    // scrollable body — the counts + kept names + warning must
    // not clip on small screens.
    isScrollControlled: true,
    backgroundColor: Ember.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetContext) => SafeArea(
      child: FastestPruneSheet(
        scopeName: scopeName,
        restoreNote: restoreNote,
        planFor: (n) => xray.planFastestPruneFor(scope, n),
        onConfirm: (plan) => xray.applyFastestPrune(plan),
        onRunTestAll: onRunTestAll,
      ),
    ),
  );
}

/// The sheet body, kept separate from [showFastestPruneSheet]
/// so widget tests can pump it directly with fake plans.
class FastestPruneSheet extends StatefulWidget {
  const FastestPruneSheet({
    super.key,
    required this.scopeName,
    this.restoreNote,
    required this.planFor,
    required this.onConfirm,
    this.onRunTestAll,
  });

  final String scopeName;
  final String? restoreNote;
  final FastestPrunePlan Function(int n) planFor;
  final Future<int> Function(FastestPrunePlan plan) onConfirm;
  final Future<void> Function()? onRunTestAll;

  @override
  State<FastestPruneSheet> createState() => _FastestPruneSheetState();
}

class _FastestPruneSheetState extends State<FastestPruneSheet> {
  int _n = 5;

  /// Build 2092 (item 8): the deletion shows busy and the
  /// sheet cannot be dismissed out from under it.
  bool _busy = false;

  /// Build 2227 (Medium B): a failed prune shows
  /// here instead of wedging the sheet busy.
  String? _error;

  Future<void> _confirm(FastestPrunePlan plan) async {
    // Build 2227 (Medium B): a throw from the
    // delete wedged the sheet — _busy stayed true,
    // PopScope blocked dismissal and Cancel was
    // disabled, with no error shown. try/catch/
    // finally: surface the failure, always reset.
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final removed = await widget.onConfirm(plan);
      if (mounted) Navigator.of(context).pop(removed);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not prune: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.planFor(_n);
    return PopScope(
      canPop: !_busy,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.content_cut_rounded,
                    size: 22,
                    color: Ember.orange,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      localizeEngineMessage(
                        AppLocalizations.of(context),
                        (AppLocalizations.of(context)
                            .emberFastestPruneSheetKeepOnlyTheFastest),
                      ),
                      style: Ember.heading.copyWith(
                        fontSize: Ember.fontHeadline,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 32),
                child: Text(
                  AppLocalizations.of(context).emberFastestPruneSheetConfigs(
                    (widget.scopeName).toString(),
                    (latDigits(plan.scopeTotal)).toString(),
                  ),
                  style: Ember.body.copyWith(color: Ember.dim),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                children: [
                  for (final n in const [3, 5, 10])
                    EmberChip(
                      label: localizeEngineMessage(
                        AppLocalizations.of(context),
                        (latDigits(n)),
                      ),
                      compact: true,
                      selected: _n == n,
                      // Build 2227 (Low B-L3): chips lock
                      // while the prune runs — changing
                      // keep mid-delete lied about what
                      // was being kept.
                      enabled: !_busy,
                      onTap: _busy ? null : () => setState(() => _n = n),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              switch (plan.state) {
                FastestPruneState.ready => _ReadyBody(
                  plan: plan,
                  restoreNote: widget.restoreNote,
                  busy: _busy,
                  onConfirm: () => _confirm(plan),
                ),
                FastestPruneState.noResults => _NotReadyBody(
                  text: AppLocalizations.of(context)
                      .emberFastestPruneSheetNoTestResultsYet,
                  // Build 2226 (Low B2): empty scope —
                  // Run Test All shows disabled, not live.
                  runTestAllEnabled: plan.scopeTotal > 0,
                  onRunTestAll: widget.onRunTestAll == null
                      ? null
                      : () async {
                          Navigator.of(context).pop();
                          await widget.onRunTestAll!();
                        },
                ),
                FastestPruneState.nothingToPrune => _NotReadyBody(
                  text: _nothingToPruneReason(
                    plan,
                    AppLocalizations.of(context),
                  ),
                  runTestAllEnabled: plan.scopeTotal > 0,
                  onRunTestAll: widget.onRunTestAll == null
                      ? null
                      : () async {
                          Navigator.of(context).pop();
                          await widget.onRunTestAll!();
                        },
                ),
              },
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: Ember.body.copyWith(color: Ember.red)),
              ],
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  // Build 2092 (item 8): Cancel is disabled
                  // while the deletion runs.
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  child: Text(
                    AppLocalizations.of(context).emberShellCancel,
                    style: Ember.body.copyWith(
                      // Build 2227 (Low B-L2): the
                      // disabled state dims too.
                      color: _busy
                          ? Ember.dim.withValues(alpha: 0.45)
                          : Ember.dim,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _nothingToPruneReason(
    FastestPrunePlan plan,
    AppLocalizations l,
  ) {
    if (plan.eligibleCount < plan.testedCount) {
      return l.emberFastestPruneSheetOnlyTestedConfigsCan(
        (latDigits(plan.eligibleCount)).toString(),
      );
    }
    if (plan.testedCount < plan.scopeTotal) {
      return l.emberFastestPruneSheetOnlyOfConfigsHave(
        (latDigits(plan.testedCount)).toString(),
        (latDigits(plan.scopeTotal)).toString(),
        (latDigits(plan.n)).toString(),
      );
    }
    return l.emberFastestPruneSheetOnlyConfigsInThis(
      (latDigits(plan.scopeTotal)).toString(),
      (latDigits(plan.n)).toString(),
    );
  }
}

/// The ready state's body: the counts, the kept names, the
/// active-profile note, the warning, and the Remove action.
class _ReadyBody extends StatelessWidget {
  const _ReadyBody({
    required this.plan,
    required this.restoreNote,
    required this.onConfirm,
    this.busy = false,
  });

  /// Build 2092 (item 8): the deletion is in flight.
  final bool busy;

  final FastestPrunePlan plan;
  final String? restoreNote;
  final Future<void> Function() onConfirm;

  @override
  Widget build(BuildContext context) {
    final keptNames = plan.keep.take(5).map((p) => p.displayName).join(' · ');
    final keptCaption = plan.keep.length > 5
        ? AppLocalizations.of(context).emberFastestPruneSheetAndMore(
            (keptNames).toString(),
            (latDigits(plan.keep.length - 5)).toString(),
          )
        : keptNames;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassCard(
          child: Column(
            children: [
              _Row(
                label: AppLocalizations.of(context).emberLabelKeep,
                value: AppLocalizations.of(context)
                    .emberFastestPruneSheetConfigs2(
                      (latDigits(plan.keep.length)).toString(),
                    ),
                caption: keptCaption.isEmpty ? null : keptCaption,
              ),
              const SizedBox(height: 10),
              _Row(
                label: AppLocalizations.of(context).remove,
                value: AppLocalizations.of(context)
                    .emberFastestPruneSheetConfigs2(
                      (latDigits(plan.remove.length)).toString(),
                    ),
                caption: plan.untestedRemoved > 0
                    ? AppLocalizations.of(context)
                          .emberFastestPruneSheetOfThemNeverTested(
                            (latDigits(plan.untestedRemoved)).toString(),
                          )
                    : null,
              ),
              const SizedBox(height: 10),
              _Row(
                label: AppLocalizations.of(context).emberLabelTested,
                value:
                    '${latDigits(plan.testedCount)} / '
                    '${latDigits(plan.scopeTotal)}',
              ),
            ],
          ),
        ),
        if (plan.activeKeptOutsideN != null) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: Ember.orange,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  localizeEngineMessage(
                    AppLocalizations.of(context),
                    (AppLocalizations.of(context)
                        .emberFastestPruneSheetIsTheActiveConfig(
                          (plan.activeKeptOutsideN!.displayName).toString(),
                          (latDigits(plan.n)).toString(),
                        )),
                  ),
                  style: Ember.body,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Text(
          localizeEngineMessage(
            AppLocalizations.of(context),
            (AppLocalizations.of(context)
                .emberFastestPruneSheetThisDeletesTheRemoved(
                  (restoreNote == null ? '' : ' $restoreNote').toString(),
                )),
          ),
          style: Ember.body,
        ),
        const SizedBox(height: 16),
        EmberButton(
          label: busy
              ? AppLocalizations.of(context).busyRemoving
              : AppLocalizations.of(context).emberFastestPruneSheetRemove(
                  (latDigits(plan.remove.length)).toString(),
                ),
          icon: Icons.delete_rounded,
          onTap: busy ? null : () => onConfirm(),
        ),
      ],
    );
  }
}

/// A non-ready state's body: the reason, and Run Test All when
/// the caller offers it.
class _NotReadyBody extends StatelessWidget {
  const _NotReadyBody({
    required this.text,
    required this.onRunTestAll,
    this.runTestAllEnabled = true,
  });

  final String text;
  final Future<void> Function()? onRunTestAll;
  final bool runTestAllEnabled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GlassCard(
        child: Text(
          localizeEngineMessage(AppLocalizations.of(context), (text)),
          style: Ember.body,
        ),
      ),
      if (onRunTestAll != null) ...[
        const SizedBox(height: 16),
        EmberButton(
          label: AppLocalizations.of(context).emberFastestPruneSheetRunTestAll,
          icon: Icons.speed_rounded,
          onTap: runTestAllEnabled ? () => onRunTestAll!() : null,
        ),
      ],
    ],
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.caption});

  final String label;
  final String value;
  final String? caption;

  @override
  // Build 2092 (item 57): the summary rows carry the
  // 48 dp floor, and the kept-names caption is capped at
  // two lines instead of growing the card without bound.
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            localizeEngineMessage(AppLocalizations.of(context), (label)),
            style: Ember.body.copyWith(color: Ember.dim),
          ),
        ),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                localizeEngineMessage(AppLocalizations.of(context), (value)),
                style: Ember.body,
              ),
              if (caption != null)
                Text(
                  localizeEngineMessage(
                    AppLocalizations.of(context),
                    (caption!),
                  ),
                  style: Ember.body.copyWith(
                    color: Ember.dim,
                    fontSize: Ember.fontSmall,
                  ),
                  textAlign: TextAlign.right,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
