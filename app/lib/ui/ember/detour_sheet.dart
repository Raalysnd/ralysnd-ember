/// Build 2245 (feature 13): the bulk Add-detour sheet —
/// opened from the servers page multi-select bar. Pick the
/// detour config, pick Replace or Add-to-all, read the
/// resulting path for the selection, then apply. Nothing
/// changes until Apply; Remove clears the selection's
/// detours.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../xray/detour.dart';
import '../../xray/xray_controller.dart';
import '../../xray/xray_models.dart';
import 'ember_format.dart';
import 'ember_theme.dart';

Future<void> showBulkDetourSheet(
  BuildContext context,
  XrayController xray,
  List<Profile> targets,
) async {
  final l = AppLocalizations.of(context);
  final targetIds = targets.map((p) => p.id).toSet();
  // Eligible detours: core-served TCP configs outside the
  // selection (a selected config cannot detour through
  // itself or a fellow target in the same apply).
  final candidates = xray.profiles
      .where((p) => !targetIds.contains(p.id) && detourEligible(p))
      .toList();
  final byId = {for (final p in xray.profiles) p.id: p};
  var mode = BulkDetourMode.replace;
  Profile? picked = candidates.firstOrNull;
  var busy = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Ember.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheetState) {
        String pathFor(Profile target) {
          final hop = picked;
          if (hop == null) {
            return detourPathText(
              target,
              byId,
              youLabel: l.ember2245DetourYou,
              exitLabel: l.ember2245DetourExit,
            );
          }
          return mode == BulkDetourMode.replace
              ? detourPathText(
                  target,
                  byId,
                  replaceWith: hop,
                  youLabel: l.ember2245DetourYou,
                  exitLabel: l.ember2245DetourExit,
                )
              : detourPathText(
                  target,
                  byId,
                  extraHop: hop,
                  youLabel: l.ember2245DetourYou,
                  exitLabel: l.ember2245DetourExit,
                );
        }

        final shownTargets = targets.take(4).toList();
        return Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            18 + MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.ember2245DetourTitle, style: Ember.heading),
                const SizedBox(height: 12),
                if (candidates.isEmpty)
                  Text(l.ember2245DetourNoneEligible, style: Ember.caption)
                else ...[
                  Text(l.ember2245DetourPick, style: Ember.caption),
                  const SizedBox(height: 6),
                  DropdownButton<Profile>(
                    value: picked,
                    isExpanded: true,
                    dropdownColor: Ember.surface,
                    style: Ember.body,
                    items: [
                      for (final c in candidates)
                        DropdownMenuItem(
                          value: c,
                          child: Text(
                            '${c.displayName} · ${c.protocol.label}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: busy
                        ? null
                        : (v) => setSheetState(() => picked = v),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<BulkDetourMode>(
                    segments: [
                      ButtonSegment(
                        value: BulkDetourMode.replace,
                        label: Text(l.ember2245DetourReplace),
                      ),
                      ButtonSegment(
                        value: BulkDetourMode.addToAll,
                        label: Text(l.ember2245DetourAddToAll),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: busy
                        ? null
                        : (v) => setSheetState(() => mode = v.first),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    mode == BulkDetourMode.replace
                        ? l.ember2245DetourReplaceHint
                        : l.ember2245DetourAddToAllHint,
                    style: Ember.caption,
                  ),
                ],
                const SizedBox(height: 14),
                Text(l.ember2245DetourPath, style: Ember.caption),
                const SizedBox(height: 4),
                for (final target in shownTargets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(pathFor(target), style: Ember.body),
                  ),
                if (targets.length > shownTargets.length)
                  Text(
                    l.ember2245DetourMorePaths(
                      latDigits(targets.length - shownTargets.length),
                    ),
                    style: Ember.caption,
                  ),
                const SizedBox(height: 16),
                if (candidates.isNotEmpty)
                  EmberButton(
                    label: l.ember2245DetourApply,
                    icon: Icons.alt_route_rounded,
                    onTap: busy || picked == null
                        ? null
                        : () async {
                            setSheetState(() => busy = true);
                            final result = await xray.applyBulkDetour2245(
                              targetIds: targetIds.toList(),
                              detourId: picked!.id,
                              mode: mode,
                            );
                            if (!sheetContext.mounted) return;
                            Navigator.of(sheetContext).pop();
                            if (!context.mounted) return;
                            final parts = [
                              l.ember2245DetourApplied(
                                latDigits(result.applied.length),
                              ),
                              if (result.skipped.isNotEmpty)
                                l.ember2245DetourSkipped(
                                  latDigits(result.skipped.length),
                                ),
                            ];
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(parts.join(' '))),
                            );
                          },
                  ),
                if (targets.any((p) => p.detourProfileId.isNotEmpty))
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setSheetState(() => busy = true);
                            final cleared = await xray.clearBulkDetour2245(
                              targetIds.toList(),
                            );
                            if (!sheetContext.mounted) return;
                            Navigator.of(sheetContext).pop();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  l.ember2245DetourApplied(latDigits(cleared)),
                                ),
                              ),
                            );
                          },
                    child: Text(
                      l.ember2245DetourRemove,
                      style: const TextStyle(color: Ember.red),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
