import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/models.dart';
import '../../core/socket_controller.dart';
import '../../widgets/active_job_banner.dart';
import '../../widgets/star_rating_input.dart';
import '../../widgets/status_chip.dart';
import '../profile/profile_screen.dart';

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _wireRealtimeAndLoad());
  }

  Future<void> _wireRealtimeAndLoad() async {
    final auth = context.read<AuthController>();
    final socket = context.read<SocketController>();
    final session = auth.session!;
    socket.connect(
      token: session.token,
      userId: session.id,
      onSignal: (_) => _load(),
    );
    await _load();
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
          _feed = feed;
          _assigned = assigned;
          _myOffers = myOffers.where((offer) => offer.status.toLowerCase() == "pending").toList();
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _playAiAudio(JobRequest request) async {
    if (request.aiAudio == null || request.aiAudio!.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No voice message for this job.")));
      }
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not play voice message.")));
      }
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
      builder: (ctx) {
        return AlertDialog(
          title: const Text("Review client"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<int>(
                valueListenable: rating,
                builder: (context, value, child) => Column(
                  children: [
                    StarRatingInput(
                      rating: value,
                      onChanged: (v) => rating.value = v,
                    ),
                    Text("Rating: $value/5"),
                  ],
                ),
              ),
              TextField(controller: comment, decoration: const InputDecoration(labelText: "Comment")),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
            FilledButton(
              onPressed: () async {
                await _api.submitReview(
                  token: session.token,
                  toHandyman: false,
                  targetId: request.clientId!,
                  senderId: session.id,
                  rating: rating.value,
                  comment: comment.text.trim(),
                );
                await _api.markReviewed(session.token, request.id, byClient: false);
                if (ctx.mounted) Navigator.pop(ctx);
                await _load();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Review submitted.")));
                }
              },
              child: const Text("Submit"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteMyOffer(String offerId) async {
    final session = context.read<AuthController>().session!;
    final previous = List<Offer>.from(_myOffers);
    setState(() {
      _myOffers = _myOffers.where((o) => o.id != offerId).toList();
    });
    try {
      await _api.deleteOffer(session.token, offerId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Offer deleted.")));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _myOffers = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))),
      );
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
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            return FractionallySizedBox(
              heightFactor: 0.72,
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 12,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 14,
                ),
                child: SingleChildScrollView(
                  child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 5,
                      decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(99)),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Send your bid",
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Set your best price and delivery estimate",
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF475569)),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: "Your price", prefixText: "Rs "),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Estimated duration",
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [1, 2, 3, 4, 6, 8, 12]
                          .map(
                            (h) => ChoiceChip(
                              label: Text("$h hr"),
                              selected: durationHours == h,
                              onSelected: (_) => setLocal(() => durationHours = h),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: message,
                      minLines: 2,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: "Message for client"),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text("Cancel"),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: _submittingOfferFor != null
                                ? null
                                : () async {
                                    if (price.text.trim().isEmpty) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text("Enter a price.")),
                                      );
                                      return;
                                    }
                                    setState(() => _submittingOfferFor = request.id);
                                    try {
                                      await _api.submitOffer(
                                        token: session.token,
                                        requestId: request.id,
                                        handymanId: session.id,
                                        price: price.text.trim(),
                                        estimatedTime: "$durationHours hour${durationHours > 1 ? "s" : ""}",
                                        message: message.text.trim(),
                                      );
                                      if (ctx.mounted) Navigator.pop(ctx);
                                      await _load();
                                      if (mounted) {
                                        ScaffoldMessenger.of(this.context).showSnackBar(
                                          const SnackBar(content: Text("Bid submitted successfully.")),
                                        );
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(this.context).showSnackBar(
                                          SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))),
                                        );
                                      }
                                    } finally {
                                      if (mounted) setState(() => _submittingOfferFor = null);
                                    }
                                  },
                            child: _submittingOfferFor == request.id
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Text("Submit bid"),
                          ),
                        ),
                      ],
                    ),
                  ],
                                ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _complete(JobRequest request) async {
    final session = context.read<AuthController>().session!;
    await _api.markComplete(session.token, request.id);
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Job marked complete.")));
    }
  }

  Future<void> _launchCall(String phone) async {
    final uri = Uri(scheme: "tel", path: phone);
    if (!await launchUrl(uri) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not open dialer.")));
    }
  }

  Future<void> _launchSms(String phone) async {
    final uri = Uri(scheme: "sms", path: phone);
    if (!await launchUrl(uri) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not open messaging app.")));
    }
  }

  Future<void> _openAssignedDetails(JobRequest job) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.58,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(ctx).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 52,
                  height: 5,
                  decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 12),
              Text("Assigned job details", style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Text("Job: ${job.aiSummary ?? job.job}"),
              Text("Status: ${job.status.toUpperCase()}"),
              Text("Amount: ${job.acceptedPrice != null ? "Rs ${job.acceptedPrice}" : "Pending"}"),
              Text("Estimated time: ${job.acceptedTime ?? "Pending"}"),
              Text("Client phone: ${job.clientPhone?.isNotEmpty == true ? job.clientPhone : "Hidden"}"),
              if (job.clientPhone?.isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _launchCall(job.clientPhone!),
                        icon: const Icon(Icons.call),
                        label: const Text("Call"),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _launchSms(job.clientPhone!),
                        icon: const Icon(Icons.sms_outlined),
                        label: const Text("Text"),
                      ),
                    ),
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
      appBar: AppBar(
        title: const Text("FixUp Handyman", style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(onPressed: auth.logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: Column(
        children: [
          if (active.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: ActiveJobBanner(
                job: active.first,
                title: "Active assigned job",
                onOpen: () => _openAssignedDetails(active.first),
              ),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: [
                  _JobsFeedTab(
                    loading: _loading,
                    jobs: _feed,
                    onRefresh: _load,
                    onOffer: _showOfferDialog,
                    submittingOfferFor: _submittingOfferFor,
                    onPlayAudio: _playAiAudio,
                    playingRequestId: _playingRequestId,
                  ),
                  _AssignedJobsTab(
                    loading: _loading,
                    jobs: _assigned,
                    onRefresh: _load,
                    onComplete: _complete,
                    onReview: _reviewClient,
                  ),
                  _MyOffersTab(offers: _myOffers, onRefresh: _load, onDelete: _deleteMyOffer),
                  const ProfileScreen(),
                ][_tab],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.local_fire_department), label: "Available"),
          NavigationDestination(icon: Icon(Icons.pending_actions), label: "Assigned"),
          NavigationDestination(icon: Icon(Icons.sell), label: "My Bids"),
          NavigationDestination(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}

class _JobsFeedTab extends StatelessWidget {
  const _JobsFeedTab({
    required this.loading,
    required this.jobs,
    required this.onRefresh,
    required this.onOffer,
    required this.submittingOfferFor,
    required this.onPlayAudio,
    required this.playingRequestId,
  });

  final bool loading;
  final List<JobRequest> jobs;
  final Future<void> Function() onRefresh;
  final Future<void> Function(JobRequest) onOffer;
  final String? submittingOfferFor;
  final Future<void> Function(JobRequest) onPlayAudio;
  final String? playingRequestId;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Colors.white, Color(0xFFEFF6FF)]),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFDDE7FF)),
            ),
            child: const Row(
              children: [
                Icon(Icons.local_fire_department, color: Color(0xFFF59E0B)),
                SizedBox(width: 8),
                Text("Live available jobs", style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (loading) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
          if (!loading && jobs.isEmpty) const Text("No available jobs."),
          for (final job in jobs)
            Card(
              child: ListTile(
                title: Row(
                  children: [
                    Expanded(child: Text(job.aiCategory ?? "General")),
                    StatusChip(status: job.status),
                  ],
                ),
                subtitle: Text("${job.aiSummary ?? job.job}\n${job.address ?? ""}"),
                isThreeLine: true,
                trailing: Wrap(
                  spacing: 8,
                  children: [
                    IconButton(
                      onPressed: () => onPlayAudio(job),
                      icon: Icon(playingRequestId == job.id ? Icons.stop_circle_outlined : Icons.play_circle_fill),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFBBF24),
                        foregroundColor: Colors.black87,
                      ),
                      onPressed: submittingOfferFor != null ? null : () => onOffer(job),
                      child: submittingOfferFor == job.id
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text("Bid"),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AssignedJobsTab extends StatelessWidget {
  const _AssignedJobsTab({
    required this.loading,
    required this.jobs,
    required this.onRefresh,
    required this.onComplete,
    required this.onReview,
  });

  final bool loading;
  final List<JobRequest> jobs;
  final Future<void> Function() onRefresh;
  final Future<void> Function(JobRequest) onComplete;
  final Future<void> Function(JobRequest) onReview;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text("Assigned jobs", style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (loading) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
          if (!loading && jobs.isEmpty) const Text("No assigned jobs."),
          for (final job in jobs)
            Card(
              child: ListTile(
                title: Row(
                  children: [
                    Expanded(child: Text(job.aiCategory ?? "General")),
                    StatusChip(status: job.status),
                  ],
                ),
                subtitle: Text(
                  "${job.aiSummary ?? job.job}\n"
                  "Amount: ${job.acceptedPrice != null ? "Rs ${job.acceptedPrice}" : "Pending"} • "
                  "Client: ${job.clientPhone?.isNotEmpty == true ? job.clientPhone : "Hidden"}",
                ),
                isThreeLine: true,
                trailing: job.status == "assigned"
                    ? FilledButton(
                        onPressed: () => onComplete(job),
                        child: const Text("Complete"),
                      )
                    : (job.status == "completed" && !job.reviewedByHandyman)
                        ? FilledButton.tonal(
                            onPressed: () => onReview(job),
                            child: const Text("Review"),
                          )
                        : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _MyOffersTab extends StatelessWidget {
  const _MyOffersTab({
    required this.offers,
    required this.onRefresh,
    required this.onDelete,
  });

  final List<Offer> offers;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String offerId) onDelete;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text("Swipe to delete pending bids", style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (offers.isEmpty) const Text("No bids posted yet."),
          for (final offer in offers)
            Dismissible(
              key: ValueKey(offer.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(color: Colors.red.shade600, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.delete, color: Colors.white),
              ),
              confirmDismiss: (_) async => offer.status == "pending",
              onDismissed: (_) => onDelete(offer.id),
              child: Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(offer.jobTitle ?? "Bid"),
                  subtitle: Text("Rs ${offer.price} • ${offer.estimatedTime}\nStatus: ${offer.status}"),
                  isThreeLine: true,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

