import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/theme.dart';

class AdminAnalyticsTab extends StatefulWidget {
  const AdminAnalyticsTab({super.key});

  @override
  State<AdminAnalyticsTab> createState() => _AdminAnalyticsTabState();
}

class _AdminAnalyticsTabState extends State<AdminAnalyticsTab> {
  final _api = ApiClient();
  Timer? _refreshTimer;
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _stats;
  Map<String, dynamic>? _calibration;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final token = context.read<AuthController>().session?.token ?? '';
      final results = await Future.wait([
        _api.adminAiStats(token),
        _api.adminAiCalibration(token),
      ]);
      if (mounted) setState(() { _stats = results[0]; _calibration = results[1]; });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _stats == null) {
      return Center(child: CircularProgressIndicator(color: context.primaryColor));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 48, color: context.textTertiary),
              const SizedBox(height: 12),
              Text("Could not reach AI service",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: context.textPrimary)),
              const SizedBox(height: 6),
              Text(_error!, textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: context.textTertiary)),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text("Retry"),
              ),
            ],
          ),
        ),
      );
    }

    if (_stats == null) return const SizedBox.shrink();

    final s = _stats!;
    final total         = (s["total_requests"] as num?)?.toInt() ?? 0;
    final last24h       = (s["last_24h_requests"] as num?)?.toInt() ?? 0;
    final llmCount      = (s["llm_used_count"] as num?)?.toInt() ?? 0;
    final localCount    = (s["local_handled_count"] as num?)?.toInt() ?? 0;
    final llmRate       = (s["llm_usage_rate"] as num?)?.toDouble() ?? 0.0;
    final avgConf       = (s["avg_confidence"] as num?)?.toDouble() ?? 0.0;
    final fallbackCount = (s["summary_fallback_count"] as num?)?.toInt() ?? 0;
    final fallbackRate  = (s["summary_fallback_rate"] as num?)?.toDouble() ?? 0.0;
    final fallbackWarn  = s["fallback_warning"] == true;

    final byCategory = (s["by_category"] as Map?)?.cast<String, dynamic>() ?? {};
    final bySource   = (s["by_source"] as Map?)?.cast<String, dynamic>() ?? {};

    final cs = _calibration;
    final calSize     = (cs?["calibration_sample_size"] as num?)?.toInt();
    final agreeRate   = (cs?["overall_agreement_rate"] as num?)?.toDouble();
    final suggestedTh = (cs?["suggested_threshold"] as num?)?.toDouble();
    final currentTh   = (cs?["current_threshold"] as num?)?.toDouble() ?? 0.75;
    final byBand      = (cs?["by_confidence_band"] as Map?)?.cast<String, dynamic>() ?? {};

    return RefreshIndicator(
      onRefresh: _load,
      color: context.primaryColor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          // ── Header ────────────────────────────────────────────────────────
          Row(
            children: [
              Text("AI Analytics",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: context.textPrimary)),
              const Spacer(),
              Container(
                width: 7, height: 7,
                decoration: BoxDecoration(color: context.successColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text("Live",
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.successColor)),
              const SizedBox(width: 6),
              _AdminIconBtn2(
                icon: Icons.refresh_rounded,
                onTap: _load,
                tooltip: "Refresh now",
                color: context.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text("Auto-refreshes every 30 s",
            style: TextStyle(fontSize: 12, color: context.textTertiary)),
          const SizedBox(height: 20),

          // ── Summary cards ─────────────────────────────────────────────────
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _StatCard(label: "Total Requests", value: "$total",
                  icon: Icons.analytics_rounded, color: context.primaryColor)),
                const SizedBox(width: 10),
                Expanded(child: _StatCard(label: "Last 24 h", value: "$last24h",
                  icon: Icons.access_time_rounded, color: context.primaryColor)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _StatCard(
                  label: "Avg Confidence",
                  value: "${(avgConf * 100).toStringAsFixed(1)}%",
                  icon: Icons.speed_rounded,
                  color: avgConf >= 0.75 ? context.successColor : context.warningColor,
                )),
                const SizedBox(width: 10),
                Expanded(child: _StatCard(
                  label: "LLM Usage Rate",
                  value: "${(llmRate * 100).toStringAsFixed(1)}%",
                  icon: Icons.psychology_rounded,
                  color: llmRate > 0.5 ? context.warningColor : context.successColor,
                )),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── Routing split ──────────────────────────────────────────────────
          _AnalyticsSectionHeader("Request Routing"),
          const SizedBox(height: 12),
          if (total > 0) ...[
            _LabeledBar(label: "Local classifier", count: localCount, total: total,
              color: context.successColor, trackColor: context.successContainer),
            const SizedBox(height: 10),
            _LabeledBar(label: "Gemini LLM", count: llmCount, total: total,
              color: context.primaryColor, trackColor: context.primaryContainer),
          ] else
            Text("No data yet.", style: TextStyle(fontSize: 13, color: context.textTertiary)),
          const SizedBox(height: 24),

          // ── Category breakdown ─────────────────────────────────────────────
          _AnalyticsSectionHeader("Requests by Category"),
          const SizedBox(height: 12),
          if (byCategory.isEmpty)
            Text("No category data yet.", style: TextStyle(fontSize: 13, color: context.textTertiary))
          else
            for (final entry in byCategory.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _LabeledBar(
                  label: entry.key,
                  count: (entry.value as num).toInt(),
                  total: total,
                  color: _categoryColor(context, entry.key),
                  trackColor: _categoryColor(context, entry.key).withValues(alpha: 0.12),
                ),
              ),
          const SizedBox(height: 24),

          // ── Source breakdown ───────────────────────────────────────────────
          if (bySource.isNotEmpty) ...[
            _AnalyticsSectionHeader("Request Source"),
            const SizedBox(height: 12),
            for (final entry in bySource.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _LabeledBar(
                  label: entry.key,
                  count: (entry.value as num).toInt(),
                  total: total,
                  color: context.primaryColor,
                  trackColor: context.primaryContainer,
                ),
              ),
            const SizedBox(height: 24),
          ],

          // ── Fallback status ────────────────────────────────────────────────
          _StatusBanner(
            icon: fallbackWarn ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
            color: fallbackWarn ? context.warningColor : context.successColor,
            bgColor: fallbackWarn ? context.warningContainer : context.successContainer,
            borderColor: fallbackWarn
                ? context.warningColor.withValues(alpha: 0.3)
                : context.successColor.withValues(alpha: 0.3),
            text: fallbackWarn
                ? "High summary fallback rate: ${(fallbackRate * 100).toStringAsFixed(1)}% ($fallbackCount requests). Check Gemini TTS pipeline."
                : "Fallback rate OK: ${(fallbackRate * 100).toStringAsFixed(1)}%",
          ),
          const SizedBox(height: 24),

          // ── Calibration ────────────────────────────────────────────────────
          _AnalyticsSectionHeader("Classifier Calibration"),
          const SizedBox(height: 6),
          Text(
            "Measures agreement between local classifier and Gemini on LLM-routed requests.",
            style: TextStyle(fontSize: 12, color: context.textTertiary, height: 1.5),
          ),
          const SizedBox(height: 14),
          if (cs?["message"] != null)
            Text(cs!["message"].toString(),
              style: TextStyle(fontSize: 13, color: context.textSecondary))
          else if (calSize != null) ...[
            Wrap(
              spacing: 8, runSpacing: 8,
              children: [
                _CalibrationPill(label: "Sample size", value: "$calSize",
                  color: context.primaryColor, bgColor: context.primaryContainer),
                _CalibrationPill(
                  label: "Agreement rate",
                  value: "${((agreeRate ?? 0) * 100).toStringAsFixed(1)}%",
                  color: (agreeRate ?? 0) >= 0.9 ? context.successColor : context.warningColor,
                  bgColor: (agreeRate ?? 0) >= 0.9 ? context.successContainer : context.warningContainer,
                ),
                _CalibrationPill(label: "Threshold", value: currentTh.toString(),
                  color: context.textSecondary, bgColor: context.surf2Color),
              ],
            ),
            if (suggestedTh != null) ...[
              const SizedBox(height: 12),
              _StatusBanner(
                icon: suggestedTh < currentTh ? Icons.trending_down_rounded : Icons.trending_up_rounded,
                color: suggestedTh < currentTh ? context.primaryColor : context.warningColor,
                bgColor: suggestedTh < currentTh ? context.primaryContainer : context.warningContainer,
                borderColor: suggestedTh < currentTh
                    ? context.primaryColor.withValues(alpha: 0.25)
                    : context.warningColor.withValues(alpha: 0.25),
                text: suggestedTh < currentTh
                    ? "Suggested threshold $suggestedTh < current $currentTh. Safe to lower — reduces LLM cost."
                    : "Suggested threshold $suggestedTh > current $currentTh. Consider raising threshold or adding training data.",
              ),
            ],
            if (byBand.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text("By confidence band",
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary)),
              const SizedBox(height: 8),
              _BandTable(bands: byBand),
            ],
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Color _categoryColor(BuildContext context, String cat) {
    switch (cat) {
      case "Plumber":      return context.primaryColor;
      case "Electrician":  return context.warningColor;
      case "Carpenter":    return context.successColor;
      case "Painter":      return context.primaryColor.withValues(alpha: 0.75);
      case "AC Technician": return context.textSecondary;
      default: return context.textTertiary;
    }
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _AnalyticsSectionHeader extends StatelessWidget {
  const _AnalyticsSectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 3, height: 16, decoration: BoxDecoration(
          color: context.primaryColor,
          borderRadius: BorderRadius.circular(2),
        )),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(
          fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
  final String label, value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.surfColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor, width: 0.8),
        boxShadow: context.cardSmShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(height: 10),
          Text(value, style: TextStyle(
            fontSize: 22, fontWeight: FontWeight.w800, color: context.textPrimary,
            letterSpacing: -0.5)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: context.textTertiary,
            fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _LabeledBar extends StatelessWidget {
  const _LabeledBar({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
    required this.trackColor,
  });
  final String label;
  final int count;
  final int total;
  final Color color;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final fraction = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(
              fontSize: 12, color: context.textSecondary, fontWeight: FontWeight.w500))),
            Text("$count  (${(fraction * 100).toStringAsFixed(1)}%)",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.textPrimary)),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (_, constraints) => Stack(
            children: [
              Container(
                height: 7, width: constraints.maxWidth,
                decoration: BoxDecoration(
                  color: trackColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Container(
                height: 7,
                width: constraints.maxWidth * fraction,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.borderColor,
    required this.text,
  });
  final IconData icon;
  final Color color, bgColor, borderColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 0.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(
            fontSize: 13, color: color, height: 1.4, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}

class _CalibrationPill extends StatelessWidget {
  const _CalibrationPill({
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });
  final String label, value;
  final Color color, bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600,
            letterSpacing: 0.3)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

class _BandTable extends StatelessWidget {
  const _BandTable({required this.bands});
  final Map<String, dynamic> bands;

  @override
  Widget build(BuildContext context) {
    final rows = bands.entries.toList();
    return Container(
      decoration: BoxDecoration(
        color: context.surfColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Table(
        columnWidths: const {
          0: FlexColumnWidth(2),
          1: FlexColumnWidth(1),
          2: FlexColumnWidth(1),
          3: FlexColumnWidth(1.5),
        },
        children: [
          TableRow(
            decoration: BoxDecoration(color: context.surf2Color),
            children: [
              _TH("Band", context),
              _TH("Total", context),
              _TH("Agree", context),
              _TH("Rate", context),
            ],
          ),
          for (final e in rows)
            TableRow(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.borderColor, width: 0.5)),
              ),
              children: [
                _TD(e.key, context),
                _TD("${(e.value as Map)["total"] ?? "-"}", context),
                _TD("${(e.value as Map)["agree"] ?? "-"}", context),
                _TD(
                  "${(((e.value as Map)["agree_rate"] as num?) ?? 0.0 * 100).toStringAsFixed(1)}%",
                  context,
                  highlight: ((e.value as Map)["agree_rate"] as num? ?? 0) >= 0.9,
                ),
              ],
            ),
        ],
      ),
    );
  }

  static Widget _TH(String text, BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    child: Text(text, style: TextStyle(
      fontSize: 11, fontWeight: FontWeight.w700, color: context.textTertiary,
      letterSpacing: 0.3)),
  );

  static Widget _TD(String text, BuildContext context, {bool highlight = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    child: Text(text, style: TextStyle(
      fontSize: 12,
      fontWeight: highlight ? FontWeight.w700 : FontWeight.w400,
      color: highlight ? context.successColor : context.textPrimary,
    )),
  );
}

class _AdminIconBtn2 extends StatelessWidget {
  const _AdminIconBtn2({required this.icon, required this.onTap, required this.color, this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 32, height: 32,
          decoration: BoxDecoration(
            color: context.surf2Color,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }
}
