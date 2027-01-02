// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'diagnostics_event.dart';
import 'diagnostics_recorder.dart';

class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({
    super.key,
    required this.recorder,
    required this.snapshotProvider,
    this.finalDrain,
  });

  final DiagnosticsRecorder recorder;
  final Map<String, Object?> Function() snapshotProvider;
  /// Optional callback that performs a final native diagnostics drain before export.
  /// Returns the drain status. When null, no final drain is attempted.
  final Future<DiagnosticsDrainStatus> Function()? finalDrain;

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  DiagnosticSeverity? _severity;
  DiagnosticCategory? _category;
  bool _exporting = false;

  Future<void> _copyReport() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    DiagnosticsDrainStatus? drainStatus;
    try {
      if (widget.finalDrain != null) {
        drainStatus = await widget.finalDrain!();
      }
      if (!mounted) return;
      final snapshot = widget.snapshotProvider();
      final text = widget.recorder.exportText(snapshot: snapshot);
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      final completeness = widget.recorder.collection.completenessStatus;
      final msg = (drainStatus == DiagnosticsDrainStatus.failed ||
              drainStatus == DiagnosticsDrainStatus.timeout ||
              drainStatus == DiagnosticsDrainStatus.bridgeUnavailable)
          ? 'Diagnostic report copied (FINAL DRAIN FAILED: ${drainStatus!.name}; report may be incomplete)'
          : 'Diagnostic report copied ($completeness)';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Diagnostic report export failed; no report copied.')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final events = widget.recorder.filtered(severity: _severity, category: _category).reversed.toList();
    final snapshot = widget.snapshotProvider();
    final collection = widget.recorder.collection;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Diagnostics'),
        actions: [
          IconButton(
            tooltip: _exporting ? 'Preparing report...' : 'Copy report',
            icon: _exporting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.copy_all_rounded),
            onPressed: _exporting ? null : _copyReport,
          ),
          IconButton(
            tooltip: 'Clear',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: const Color(0xFF111114),
                  title: const Text('Clear diagnostics?'),
                  content: const Text('This clears the current session diagnostic history.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
                  ],
                ),
              );
              if (ok == true) {
                setState(() => widget.recorder.clear());
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Overview', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('Events: ${widget.recorder.events.length}', style: const TextStyle(color: Colors.white70)),
                Text('Errors: ${widget.recorder.errorCount}', style: const TextStyle(color: Colors.white70)),
                Text('Warnings: ${widget.recorder.warningCount}', style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 8),
                const Text('Physical audible output: Unknown (not measurable by app).',
                    style: TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Collection', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('Completeness: ${collection.completenessStatus}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Text('Final drain attempted: ${collection.finalDrainAttempted}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Text('Final drain completed: ${collection.finalDrainCompleted}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Text('Final drain status: ${collection.finalDrainStatus.name}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Text('Drain attempts: ${collection.drainAttempts} (ok ${collection.drainSuccesses}, fail ${collection.drainFailures})', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Text('Native rows drained: ${collection.nativeEventsDrained}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Text('Mapped: ${collection.eventsMapped}  Ignored: ${collection.eventsIgnored}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Text('Queue overflow: ${collection.queueOverflowStatus}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                if (collection.lastDrainError.isNotEmpty)
                  Text('Last drain error: ${collection.lastDrainError}', style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                const SizedBox(height: 8),
                const Text('Export performs a final native drain before copying. Completeness is about diagnostics collection only.',
                    style: TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Playback snapshot', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (final e in snapshot.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${e.key}: ${e.value}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                label: const Text('Errors'),
                selected: _severity == DiagnosticSeverity.error,
                onSelected: (v) => setState(() => _severity = v ? DiagnosticSeverity.error : null),
              ),
              FilterChip(
                label: const Text('Warnings'),
                selected: _severity == DiagnosticSeverity.warning,
                onSelected: (v) => setState(() => _severity = v ? DiagnosticSeverity.warning : null),
              ),
              FilterChip(
                label: const Text('Playback'),
                selected: _category == DiagnosticCategory.playback,
                onSelected: (v) => setState(() => _category = v ? DiagnosticCategory.playback : null),
              ),
              FilterChip(
                label: const Text('Transitions'),
                selected: _category == DiagnosticCategory.mediaTransition,
                onSelected: (v) => setState(() => _category = v ? DiagnosticCategory.mediaTransition : null),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (events.isEmpty)
            _card(child: const Text('No diagnostic events recorded yet.', style: TextStyle(color: Colors.white70)))
          else
            for (final e in events)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('[${e.severity.name}] [${e.category.name}]', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                      const SizedBox(height: 4),
                      Text(e.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      if (e.message.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(e.message, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(e.timestamp.toIso8601String(), style: const TextStyle(color: Colors.white38, fontSize: 11)),
                      ),
                      if (e.safeContext.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('Context: ${e.safeContext}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111114),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: child,
    );
  }
}
