import 'dart:convert';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/models.dart';
import '../../core/socket_controller.dart';
import '../../core/theme.dart';
import '../../widgets/active_job_banner.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/city_map_preview.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/star_rating_input.dart';
import '../../widgets/status_chip.dart';
import '../profile/profile_screen.dart';

double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0;
  final dLat = (lat2 - lat1) * pi / 180;
  final dLon = (lon2 - lon1) * pi / 180;
  final a = sin(dLat / 2) * sin(dLat / 2) +
      cos(lat1 * pi / 180) * cos(lat2 * pi / 180) * sin(dLon / 2) * sin(dLon / 2);
  return r * 2 * atan2(sqrt(a), sqrt(1 - a));
}

class HandymanHomeScreen extends StatefulWidget {
  const HandymanHomeScreen({super.key});

  @override
  State<HandymanHomeScreen> createState() => _HandymanHomeScreenState();
}

class _HandymanHomeScreenState extends State<HandymanHomeScreen> {
  final _api = ApiClient();
  final _player = AudioPlayer();
  int _tab = 0;
  bool _loading = false;
  String? _submittingOfferFor;
  List<JobRequest> _feed = const [];
  List<JobRequest> _assigned = const [];
  List<Offer> _myOffers = const [];
  String? _playingRequestId;
  double? _handymanLat;
  double? _handymanLng;

  static const double _radiusKm = 15.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _wireRealtimeAndLoad());
  }

  Future<void> _wireRealtimeAndLoad() async {
    final auth = context.read<AuthController>();
    final socket = context.read<SocketController>();
    final session = auth.session!;
    socket.connect(token: session.token, userId: session.id, onSignal: (_) => _load());
    await _promptHandymanLocation();
    await _load();
  }

  Future<void> _promptHandymanLocation() async {
    if (!mounted) return;
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    final permission = await Geolocator.checkPermission();
    if (serviceEnabled &&
        (permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse)) {
      await _fetchHandymanLocation();
      return;
    }
    final allow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.location_on_rounded, color: context.primaryColor),
            const SizedBox(width: 10),
            const Text("Enable Location"),
          ],
        ),
        content: const Text(
          "Share your location to see job requests within 15 km of you and show clients how far you are.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Skip"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Allow"),
          ),
        ],
      ),
    );
    if (allow != true) return;
    await _fetchHandymanLocation();
  }

  Future<void> _fetchHandymanLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }
      if (permission == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (mounted) setState(() { _handymanLat = pos.latitude; _handymanLng = pos.longitude; });
    } catch (_) {}
  }

  List<JobRequest> _filterFeedByRadius(List<JobRequest> raw) {
    if (_handymanLat == null || _handymanLng == null) return raw;
    return raw.where((job) {
      final jobLat = job.locationLat;
      final jobLng = job.locationLng;
      if (jobLat == null || jobLng == null) return true;
      return _distanceKm(_handymanLat!, _handymanLng!, jobLat, jobLng) <= _radiusKm;
    }).toList();
  }

  Future<void> _load() async {
    final session = context.read<AuthController>().session!;
    setState(() => _loading = true);
    try {
      final feed = await _api.handymanFeed(session.id, session.token);
      final assigned = await _api.handymanAssigned(session.id, session.token);
      final myOffers = await _api.handymanOffers(session.id, session.token);
      if (mounted) {
        setState(() {
          _feed = _filterFeedByRadius(feed);
          _assigned = assigned;
          _myOffers = myOffers.where((o) => o.status.toLowerCase() == "pending").toList();
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _playAiAudio(JobRequest request) async {
    if (request.aiAudio == null || request.aiAudio!.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No voice message for this job.")));
      return;
    }
    try {
      if (_playingRequestId == request.id) {
        await _player.stop();
        if (mounted) setState(() => _playingRequestId = null);
        return;
      }
      final bytes = base64Decode(request.aiAudio!);
      await _player.play(BytesSource(bytes));
      if (mounted) setState(() => _playingRequestId = request.id);
      _player.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playingRequestId = null);
      });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not play voice message.")));
    }
  }

  Future<void> _reviewClient(JobRequest request) async {
    final session = context.read<AuthController>().session!;
    if (request.clientId == null || request.clientId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Client not found for this job.")));
      return;
    }
    final rating = ValueNotifier<int>(5);
    final comment = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => _ReviewDialog(
        title: "Review client", rating: rating, comment: comment,
        onSubmit: () async {
          await _api.submitReview(
            token: session.token, toHandyman: false, targetId: request.clientId!,
            senderId: session.id, rating: rating.value, comment: comment.text.trim(),
          );
          await _api.markReviewed(session.token, request.id, byClient: false);
          if (ctx.mounted) Navigator.pop(ctx);
          await _load();
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Review submitted.")));
        },
      ),
    );
  }

  Future<void> _deleteMyOffer(String offerId) async {
    final session = context.read<AuthController>().session!;
    final previous = List<Offer>.from(_myOffers);
    setState(() => _myOffers = _myOffers.where((o) => o.id != offerId).toList());
    try {
      await _api.deleteOffer(session.token, offerId);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Offer deleted.")));
    } catch (e) {
      if (!mounted) return;
      setState(() => _myOffers = previous);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))));
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _showOfferDialog(JobRequest request) async {
    if (_submittingOfferFor != null) return;
    final session = context.read<AuthController>().session!;
    final price = TextEditingController();
    int durationHours = 1;
    final message = TextEditingController();
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setLocal) => FractionallySizedBox(
          heightFactor: 0.75,
          child: Container(
            decoration: BoxDecoration(
              color: context.bgColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: context.sheetShadow,
            ),
            padding: EdgeInsets.only(left: 20, right: 20, top: 8, bottom: MediaQuery.of(context).viewInsets.bottom + 16),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SheetHandle(),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 42, height: 42,
                        decoration: BoxDecoration(color: context.primaryContainer, borderRadius: BorderRadius.circular(12)),
                        child: Icon(Icons.local_offer_rounded, color: context.primaryColor, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text("Submit your bid", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
                        Text("Set a competitive price", style: TextStyle(fontSize: 12, color: context.textTertiary)),
                      ]),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.surf2Color,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: context.borderColor, width: 0.8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.work_outline_rounded, size: 16, color: context.textTertiary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(request.aiSummary ?? request.job, style: TextStyle(fontSize: 13, color: context.textSecondary, height: 1.4), maxLines: 2, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: price, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: "Your price", prefixText: "Rs ", prefixIcon: Icon(Icons.payments_outlined, size: 20)),
                  ),
                  const SizedBox(height: 16),
                  Text("Estimated duration", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8, runSpacing: 8,
                    children: [1, 2, 3, 4, 6, 8, 12].map((h) => _DurationChip(
                      hours: h, selected: durationHours == h,
                      onTap: () => setLocal(() => durationHours = h),
                    )).toList(),
                  ),
                  const SizedBox(height: 16),
                  TextField(controller: message, minLines: 2, maxLines: 3, decoration: const InputDecoration(labelText: "Message for client (optional)", alignLabelWithHint: true)),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel"))),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: _submittingOfferFor != null ? null : () async {
                            if (price.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Enter a price.")));
                              return;
                            }
                            setState(() => _submittingOfferFor = request.id);
                            try {
                              await _api.submitOffer(
                                token: session.token, requestId: request.id,
                                handymanId: session.id, price: price.text.trim(),
                                estimatedTime: "$durationHours hour${durationHours > 1 ? 's' : ''}",
                                message: message.text.trim(),
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              await _load();
                              if (mounted) ScaffoldMessenger.of(this.context).showSnackBar(const SnackBar(content: Text("Bid submitted successfully.")));
                            } catch (e) {
                              if (mounted) ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))));
                            } finally {
                              if (mounted) setState(() => _submittingOfferFor = null);
                            }
                          },
                          child: _submittingOfferFor == request.id
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text("Submit bid"),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _complete(JobRequest request) async {
    final session = context.read<AuthController>().session!;
    await _api.markComplete(session.token, request.id);
    await _load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Job marked complete.")));
  }

  Future<void> _openInGoogleMaps(double lat, double lng) async {
    final uri = Uri.parse("https://www.google.com/maps/search/?api=1&query=$lat,$lng");
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not open Google Maps.")));
    }
  }

  Future<void> _launchCall(String phone) async {
    final uri = Uri(scheme: "tel", path: phone);
    if (!await launchUrl(uri) && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not open dialer.")));
  }

  Future<void> _launchSms(String phone) async {
    final uri = Uri(scheme: "sms", path: phone);
    if (!await launchUrl(uri) && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not open messaging app.")));
  }

  Future<void> _openAssignedDetails(JobRequest job) async {
    await showModalBottomSheet<void>(
      context: context, backgroundColor: Colors.transparent, isScrollControlled: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.72,
        child: Container(
          decoration: BoxDecoration(
            color: context.bgColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: context.sheetShadow,
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SheetHandle(),
              const SizedBox(height: 16),
              Text("Assigned job details", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: context.textPrimary)),
              const SizedBox(height: 16),
              _DetailRow(icon: Icons.work_outline_rounded, label: "Job", value: job.aiSummary ?? job.job),
              _DetailRow(icon: Icons.info_outline_rounded, label: "Status", value: job.status.toUpperCase()),
              _DetailRow(icon: Icons.payments_outlined, label: "Amount", value: job.acceptedPrice != null ? "Rs ${job.acceptedPrice}" : "Pending"),
              _DetailRow(icon: Icons.schedule_outlined, label: "Est. time", value: job.acceptedTime ?? "Pending"),
              if (job.displayAddress?.isNotEmpty == true)
                _DetailRow(icon: Icons.location_on_outlined, label: "Address", value: job.displayAddress!),
              _DetailRow(icon: Icons.phone_outlined, label: "Client", value: job.clientPhone?.isNotEmpty == true ? job.clientPhone! : "Hidden"),
              if (job.locationLat != null && job.locationLng != null) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _openInGoogleMaps(job.locationLat!, job.locationLng!),
                    icon: const Icon(Icons.navigation_rounded, size: 16),
                    label: const Text("Navigate to client"),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1A73E8),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
              if (job.clientPhone?.isNotEmpty == true) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: FilledButton.icon(onPressed: () => _launchCall(job.clientPhone!), icon: const Icon(Icons.call_rounded, size: 16), label: const Text("Call"))),
                    const SizedBox(width: 10),
                    Expanded(child: OutlinedButton.icon(onPressed: () => _launchSms(job.clientPhone!), icon: const Icon(Icons.sms_outlined, size: 16), label: const Text("Message"))),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthController>();
    final active = _assigned.where((r) => r.status == "assigned").toList();

    return Scaffold(
      backgroundColor: context.bgColor,
      drawer: const AppDrawer(),
      appBar: _HandymanAppBar(name: auth.session?.firstName ?? "Handyman"),
      body: Column(
        children: [
          if (active.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ActiveJobBanner(job: active.first, title: "Active assigned job", onOpen: () => _openAssignedDetails(active.first)),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: [
                  _JobsFeedTab(loading: _loading, jobs: _feed, onRefresh: _load, onOffer: _showOfferDialog, submittingOfferFor: _submittingOfferFor, onPlayAudio: _playAiAudio, playingRequestId: _playingRequestId, handymanLat: _handymanLat, handymanLng: _handymanLng),
                  _AssignedJobsTab(loading: _loading, jobs: _assigned, onRefresh: _load, onComplete: _complete, onReview: _reviewClient),
                  _MyOffersTab(offers: _myOffers, onRefresh: _load, onDelete: _deleteMyOffer),
                  const ProfileScreen(),
                ][_tab],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.bgColor,
          boxShadow: context.cardShadow,
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.local_fire_department_rounded), label: "Available"),
            NavigationDestination(icon: Icon(Icons.pending_actions_rounded), label: "Assigned"),
            NavigationDestination(icon: Icon(Icons.local_offer_rounded), label: "My Bids"),
            NavigationDestination(icon: Icon(Icons.person_2_rounded), label: "Profile"),
          ],
        ),
      ),
    );
  }
}

// ── App Bar ───────────────────────────────────────────────────────────────────

class _HandymanAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _HandymanAppBar({required this.name});
  final String name;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      elevation: 0, scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      leading: Builder(
        builder: (ctx) => Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Container(
            decoration: BoxDecoration(
              color: context.bgColor,
              shape: BoxShape.circle,
              boxShadow: context.cardSmShadow,
            ),
            child: IconButton(
              onPressed: () => Scaffold.of(ctx).openDrawer(),
              icon: const Icon(Icons.menu_rounded, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: context.textSecondary,
                shape: const CircleBorder(),
              ),
            ),
          ),
        ),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Hello, $name 👋", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary)),
          Text("FixUp Handyman", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: context.textTertiary)),
        ],
      ),
    );
  }
}

// ── Jobs Feed Tab ─────────────────────────────────────────────────────────────

class _JobsFeedTab extends StatelessWidget {
  const _JobsFeedTab({
    required this.loading, required this.jobs, required this.onRefresh,
    required this.onOffer, required this.submittingOfferFor,
    required this.onPlayAudio, required this.playingRequestId,
    this.handymanLat, this.handymanLng,
  });
  final bool loading;
  final List<JobRequest> jobs;
  final Future<void> Function() onRefresh;
  final Future<void> Function(JobRequest) onOffer;
  final String? submittingOfferFor;
  final Future<void> Function(JobRequest) onPlayAudio;
  final String? playingRequestId;
  final double? handymanLat;
  final double? handymanLng;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh, color: context.primaryColor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: context.surfColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.borderColor, width: 0.8),
              boxShadow: context.cardSmShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    color: context.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.local_fire_department_rounded, color: context.primaryColor, size: 20),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Live available jobs", style: TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15, color: context.textPrimary)),
                    Text("${jobs.length} job${jobs.length == 1 ? '' : 's'} in your area",
                      style: TextStyle(fontSize: 11, color: context.textTertiary)),
                  ],
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: context.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text("${jobs.length}", style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: context.primaryColor)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (loading)
            const SkeletonList(count: 3, type: SkeletonType.feed)
          else if (jobs.isEmpty)
            EmptyState(
              icon: Icons.search_off_rounded, title: "No jobs available",
              subtitle: "Check back soon — new requests are added in real time.",
              iconColor: context.warningColor, iconBackgroundColor: context.warningContainer,
            )
          else
            ...jobs.map((job) => _FeedJobCard(
              job: job, submittingOfferFor: submittingOfferFor,
              onOffer: () => onOffer(job), onPlayAudio: () => onPlayAudio(job),
              isPlaying: playingRequestId == job.id,
              handymanLat: handymanLat, handymanLng: handymanLng,
            )),
        ],
      ),
    );
  }
}

class _FeedJobCard extends StatelessWidget {
  const _FeedJobCard({required this.job, required this.submittingOfferFor, required this.onOffer, required this.onPlayAudio, required this.isPlaying, this.handymanLat, this.handymanLng});
  final JobRequest job;
  final String? submittingOfferFor;
  final VoidCallback onOffer, onPlayAudio;
  final bool isPlaying;
  final double? handymanLat;
  final double? handymanLng;

  static const Map<String, IconData> _icons = {
    "electrician": Icons.bolt_rounded, "plumber": Icons.plumbing_rounded,
    "carpenter": Icons.carpenter, "painter": Icons.format_paint_rounded,
    "ac technician": Icons.ac_unit_rounded, "general handyman": Icons.handyman_rounded,
    "other": Icons.build_rounded,
  };

  IconData _icon(String? cat) => _icons[cat?.toLowerCase() ?? ""] ?? Icons.build_rounded;

  @override
  Widget build(BuildContext context) {
    final category = job.aiCategory ?? "General";
    final hasAudio = job.aiAudio != null && job.aiAudio!.isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: context.bgColor, borderRadius: BorderRadius.circular(20), boxShadow: context.cardShadow),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: context.primaryContainer, borderRadius: BorderRadius.circular(10)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(_icon(category), size: 13, color: context.primaryColor),
                    const SizedBox(width: 5),
                    Text(category, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.primaryColor)),
                  ]),
                ),
                const Spacer(),
                if (hasAudio)
                  GestureDetector(
                    onTap: onPlayAudio,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 36, height: 36,
                      decoration: BoxDecoration(color: isPlaying ? AppColors.error : context.primaryContainer, borderRadius: BorderRadius.circular(10)),
                      child: Icon(isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 20, color: isPlaying ? Colors.white : context.primaryColor),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(job.aiSummary ?? job.job, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.textPrimary, height: 1.45)),
            if (job.displayAddress?.isNotEmpty == true) ...[
              const SizedBox(height: 6),
              Row(children: [
                Icon(Icons.location_on_outlined, size: 13, color: context.textTertiary),
                const SizedBox(width: 4),
                Expanded(child: Text(job.displayAddress!, style: TextStyle(fontSize: 12, color: context.textTertiary), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ],
            if (job.locationLat != null && job.locationLng != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: CityMapPreview(
                  city: job.displayAddress ?? "",
                  exactLat: job.locationLat,
                  exactLng: job.locationLng,
                  handymanLat: handymanLat,
                  handymanLng: handymanLng,
                ),
              ),
            ],
            Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1, color: context.borderColor)),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                onPressed: submittingOfferFor != null ? null : onOffer,
                icon: submittingOfferFor == job.id ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.local_offer_rounded, size: 16),
                label: Text(submittingOfferFor == job.id ? "Submitting..." : "Submit bid"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Assigned Jobs Tab ─────────────────────────────────────────────────────────

class _AssignedJobsTab extends StatelessWidget {
  const _AssignedJobsTab({required this.loading, required this.jobs, required this.onRefresh, required this.onComplete, required this.onReview});
  final bool loading;
  final List<JobRequest> jobs;
  final Future<void> Function() onRefresh;
  final Future<void> Function(JobRequest) onComplete;
  final Future<void> Function(JobRequest) onReview;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh, color: context.primaryColor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          SectionHeader(title: "Assigned jobs", count: loading ? null : jobs.length, subtitle: "Jobs assigned to you"),
          if (loading)
            const SkeletonList(count: 2)
          else if (jobs.isEmpty)
            const EmptyState(icon: Icons.pending_actions_rounded, title: "No assigned jobs", subtitle: "When a client accepts your bid, the job appears here.")
          else
            ...jobs.map((job) => _AssignedJobCard(job: job, onComplete: () => onComplete(job), onReview: () => onReview(job))),
        ],
      ),
    );
  }
}

class _AssignedJobCard extends StatelessWidget {
  const _AssignedJobCard({required this.job, required this.onComplete, required this.onReview});
  final JobRequest job;
  final VoidCallback onComplete, onReview;

  @override
  Widget build(BuildContext context) {
    final isCompleted = job.status == "completed";
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: context.bgColor, borderRadius: BorderRadius.circular(20), boxShadow: context.cardShadow),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(job.aiCategory ?? "General", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary))),
              StatusChip(status: job.status),
            ]),
            const SizedBox(height: 8),
            Text(job.aiSummary ?? job.job, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: context.textSecondary, height: 1.4)),
            const SizedBox(height: 8),
            Row(children: [
              if (job.acceptedPrice != null) ...[
                Icon(Icons.payments_outlined, size: 13, color: context.textTertiary),
                const SizedBox(width: 4),
                Text("Rs ${job.acceptedPrice}", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.textSecondary)),
                const SizedBox(width: 12),
              ],
              if (job.clientPhone?.isNotEmpty == true) ...[
                Icon(Icons.phone_outlined, size: 13, color: context.textTertiary),
                const SizedBox(width: 4),
                Text(job.clientPhone!, style: TextStyle(fontSize: 12, color: context.textSecondary)),
              ],
            ]),
            Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1, color: context.borderColor)),
            if (job.status == "assigned")
              SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: onComplete, icon: const Icon(Icons.check_rounded, size: 16), label: const Text("Mark as complete")))
            else if (isCompleted && !job.reviewedByHandyman)
              SizedBox(width: double.infinity, child: FilledButton.tonal(onPressed: onReview, child: const Text("Leave client review"))),
          ],
        ),
      ),
    );
  }
}

// ── My Offers Tab ─────────────────────────────────────────────────────────────

class _MyOffersTab extends StatelessWidget {
  const _MyOffersTab({required this.offers, required this.onRefresh, required this.onDelete});
  final List<Offer> offers;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String) onDelete;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh, color: context.primaryColor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          SectionHeader(title: "My pending bids", count: offers.isNotEmpty ? offers.length : null, subtitle: "Swipe left to withdraw a bid"),
          if (offers.isEmpty)
            const EmptyState(icon: Icons.local_offer_outlined, title: "No pending bids", subtitle: "Bids you submit will appear here.")
          else
            ...offers.map((offer) => Dismissible(
              key: ValueKey(offer.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight, padding: const EdgeInsets.symmetric(horizontal: 20), margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(16)),
                child: const Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.delete_rounded, color: Colors.white, size: 24),
                  SizedBox(height: 4),
                  Text("Withdraw", style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                ]),
              ),
              confirmDismiss: (_) async => offer.status == "pending",
              onDismissed: (_) => onDelete(offer.id),
              child: _OfferBidCard(offer: offer),
            )),
        ],
      ),
    );
  }
}

class _OfferBidCard extends StatelessWidget {
  const _OfferBidCard({required this.offer});
  final Offer offer;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: context.bgColor, borderRadius: BorderRadius.circular(18), boxShadow: context.cardShadow),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(offer.jobTitle ?? "Job", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis)),
            StatusChip(status: offer.status),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: context.successContainer, borderRadius: BorderRadius.circular(8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.payments_rounded, size: 13, color: context.successColor),
                const SizedBox(width: 4),
                Text("Rs ${offer.price}", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.successColor)),
              ]),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: context.warningContainer, borderRadius: BorderRadius.circular(8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.schedule_rounded, size: 13, color: context.warningColor),
                const SizedBox(width: 4),
                Text(offer.estimatedTime, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.warningColor)),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.swipe_left_rounded, size: 13, color: context.textTertiary),
            const SizedBox(width: 4),
            Text("Swipe left to withdraw", style: TextStyle(fontSize: 11, color: context.textTertiary)),
          ]),
        ],
      ),
    );
  }
}

// ── Reusable sub-widgets ──────────────────────────────────────────────────────

class _DurationChip extends StatelessWidget {
  const _DurationChip({required this.hours, required this.selected, required this.onTap});
  final int hours;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? context.primaryColor : context.bgColor,
          borderRadius: BorderRadius.circular(10),
          boxShadow: selected ? context.buttonShadow : context.cardSmShadow,
          border: Border.all(color: selected ? context.primaryColor : context.borderColor),
        ),
        child: Text("$hours hr", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: selected ? Colors.white : context.textSecondary)),
      ),
    );
  }
}

class _ReviewDialog extends StatelessWidget {
  const _ReviewDialog({required this.title, required this.rating, required this.comment, required this.onSubmit});
  final String title;
  final ValueNotifier<int> rating;
  final TextEditingController comment;
  final Future<void> Function() onSubmit;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Your rating", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textSecondary)),
          const SizedBox(height: 8),
          ValueListenableBuilder<int>(
            valueListenable: rating,
            builder: (_, value, __) => Column(children: [
              StarRatingInput(rating: value, onChanged: (v) => rating.value = v),
              const SizedBox(height: 6),
              Text("$value / 5 stars", style: TextStyle(fontSize: 13, color: context.textSecondary)),
            ]),
          ),
          const SizedBox(height: 14),
          TextField(controller: comment, minLines: 2, maxLines: 3, decoration: const InputDecoration(labelText: "Comment (optional)", alignLabelWithHint: true)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        FilledButton(onPressed: onSubmit, child: const Text("Submit")),
      ],
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40, height: 4,
        decoration: BoxDecoration(color: context.borderColor, borderRadius: BorderRadius.circular(99)),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: context.textTertiary),
          const SizedBox(width: 10),
          Text("$label: ", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textSecondary)),
          Expanded(child: Text(value, style: TextStyle(fontSize: 13, color: context.textPrimary, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}
