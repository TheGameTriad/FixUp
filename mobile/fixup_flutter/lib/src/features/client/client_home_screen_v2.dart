import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/models.dart';
import '../../core/socket_controller.dart';
import '../../widgets/active_job_banner.dart';
import '../../widgets/city_map_preview.dart';
import '../../widgets/star_rating_input.dart';
import '../../widgets/status_chip.dart';
import '../profile/profile_screen.dart';

class ClientHomeScreenV2 extends StatefulWidget {
  const ClientHomeScreenV2({super.key});

  @override
  State<ClientHomeScreenV2> createState() => _ClientHomeScreenV2State();
}

class _ClientHomeScreenV2State extends State<ClientHomeScreenV2> {
  static const cities = ["Islamabad", "Rawalpindi", "Lahore", "Karachi", "Peshawar", "Faisalabad"];

  final _api = ApiClient();
  final _speech = SpeechToText();
  final _requestText = TextEditingController();

  int _tab = 0;
  bool _loading = false;
  bool _postingText = false;
  bool _postingVoice = false;
  bool _listening = false;
  String _selectedCity = cities.first;
  String _voiceText = "";
  List<JobRequest> _requests = const [];

  bool get _busy => _postingText || _postingVoice || _listening;
  bool get _hasAssignedJob => _requests.any((r) => r.status == "assigned");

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
      onSignal: (_) => _fetchRequests(),
    );
    await _fetchRequests();
  }

  Future<void> _fetchRequests() async {
    final session = context.read<AuthController>().session!;
    setState(() => _loading = true);
    try {
      final jobs = await _api.clientRequests(session.id, session.token);
      if (mounted) setState(() => _requests = jobs);
    } catch (_) {
      if (mounted) setState(() => _requests = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Colors.red.shade700 : null,
        content: Text(message),
      ),
    );
  }

  Future<void> _createByText() async {
    if (_busy) return;
    if (_hasAssignedJob) {
      _toast("Please complete your active job before posting a new one.", error: true);
      return;
    }
    final text = _requestText.text.trim();
    if (text.isEmpty) {
      _toast("Please describe your issue first.", error: true);
      return;
    }
    setState(() => _postingText = true);
    final session = context.read<AuthController>().session!;
    try {
      await _api.createRequestFromText(
        token: session.token,
        clientId: session.id,
        text: text,
        area: _selectedCity,
      );
      _requestText.clear();
      await _fetchRequests();
      _toast("Job request posted successfully.");
    } catch (e) {
      _toast(e.toString().replaceFirst("Exception: ", ""), error: true);
    } finally {
      if (mounted) setState(() => _postingText = false);
    }
  }

  Future<void> _createByVoice() async {
    if (_postingText || _postingVoice) return;
    if (_hasAssignedJob) {
      _toast("Please complete your active job before posting a new one.", error: true);
      return;
    }

    if (_listening) {
      await _stopVoiceAndReview();
      return;
    }

    final hasSpeech = await _speech.initialize();
    if (!hasSpeech) {
      _toast("Voice recognition unavailable on this device.", error: true);
      return;
    }

    setState(() {
      _listening = true;
      _voiceText = "";
    });

    await _speech.listen(
      listenFor: const Duration(minutes: 1),
      pauseFor: const Duration(seconds: 3),
      onResult: (result) {
        setState(() {
          _voiceText = result.recognizedWords;
        });
      },
    );
    _toast("Recording started. Tap again to stop and review.");
  }

  Future<void> _stopVoiceAndReview() async {
    final session = context.read<AuthController>().session!;
    await _speech.stop();
    setState(() => _listening = false);

    final transcript = _voiceText.trim();
    if (transcript.isEmpty) {
      _toast("No voice detected. Please try again.", error: true);
      return;
    }

    setState(() => _postingVoice = true);
    try {
      final aiData = await _api.analyzeText(
        token: session.token,
        text: transcript,
      );
      if (!mounted) return;

      String draftLocation = _selectedCity;
      final urduController = TextEditingController(
        text: aiData["urduSummary"]?.toString().trim().isNotEmpty == true
            ? aiData["urduSummary"].toString()
            : transcript,
      );
      final rawInput = aiData["transcript"]?.toString().trim().isNotEmpty == true
          ? aiData["transcript"].toString()
          : transcript;
      final category = aiData["category"]?.toString().trim().isNotEmpty == true
          ? aiData["category"].toString()
          : "Other";
      final audioBase64 = aiData["audioBase64"]?.toString() ?? "";

      final action = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          return StatefulBuilder(
            builder: (ctx2, setLocal) {
              return Container(
                decoration: BoxDecoration(
                  color: Theme.of(ctx2).colorScheme.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: MediaQuery.of(ctx2).viewInsets.bottom + 16,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 48,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade400,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text("Review AI request", style: Theme.of(ctx2).textTheme.titleLarge),
                      const SizedBox(height: 10),
                      Text(
                        "Your voice transcript",
                        style: Theme.of(ctx2).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(rawInput),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: draftLocation,
                        decoration: const InputDecoration(labelText: "Location"),
                        items: cities.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setLocal(() => draftLocation = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: urduController,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(labelText: "Urdu summary (editable)"),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.pop(ctx2, "retry"),
                              icon: const Icon(Icons.replay_circle_filled_outlined),
                              label: const Text("Record again"),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () async {
                                await _api.createRequestFromAiData(
                                  token: session.token,
                                  clientId: session.id,
                                  area: draftLocation,
                                  category: category,
                                  urduSummary: urduController.text.trim(),
                                  audioBase64: audioBase64,
                                  rawInput: rawInput,
                                );
                                if (ctx2.mounted) Navigator.pop(ctx2, "posted");
                              },
                              icon: const Icon(Icons.publish),
                              label: const Text("Post request"),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );

      if (action == "retry" && mounted) {
        setState(() => _selectedCity = draftLocation);
        await _createByVoice();
      } else if (action == "posted" && mounted) {
        setState(() => _selectedCity = draftLocation);
        await _fetchRequests();
        _toast("Voice request posted.");
      }
    } catch (e) {
      _toast(e.toString().replaceFirst("Exception: ", ""), error: true);
    } finally {
      if (mounted) setState(() => _postingVoice = false);
    }
  }

  Future<void> _openOffers(JobRequest job) async {
    final session = context.read<AuthController>().session!;
    try {
      final offers = await _api.offersForJob(job.id, session.token);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          return FractionallySizedBox(
            heightFactor: 0.72,
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Center(
                      child: Container(
                        width: 52,
                        height: 5,
                        decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(99)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Bids for your job",
                      textAlign: TextAlign.center,
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Choose the best offer based on price, time, and message",
                      textAlign: TextAlign.center,
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: const Color(0xFF475569)),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: offers.isEmpty
                          ? const Center(child: Text("No bids yet."))
                          : ListView.builder(
                              itemCount: offers.length,
                              itemBuilder: (_, i) {
                                final offer = offers[i];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            CircleAvatar(
                                              backgroundColor: const Color(0xFFE2E8F0),
                                              child: Text(
                                                (offer.handymanName ?? "H").trim().isNotEmpty
                                                    ? (offer.handymanName ?? "H").trim().substring(0, 1).toUpperCase()
                                                    : "H",
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                offer.handymanName ?? "Handyman",
                                                textAlign: TextAlign.left,
                                                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                              ),
                                            ),
                                            FilledButton(
                                              onPressed: _busy
                                                  ? null
                                                  : () async {
                                                      await _api.acceptOffer(session.token, offer.id, job.id);
                                                      if (ctx.mounted) Navigator.pop(ctx);
                                                      await _fetchRequests();
                                                      _toast("Bid accepted.");
                                                    },
                                              child: const Text("Accept"),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            Chip(label: Text("PKR ${offer.price}")),
                                            Chip(
                                              avatar: const Icon(Icons.schedule, size: 16),
                                              label: Text(offer.estimatedTime),
                                            ),
                                          ],
                                        ),
                                        if (offer.message.trim().isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            offer.message,
                                            style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(color: const Color(0xFF334155)),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    } catch (e) {
      _toast(e.toString().replaceFirst("Exception: ", ""), error: true);
    }
  }

  Future<void> _complete(JobRequest job) async {
    final session = context.read<AuthController>().session!;
    await _api.markComplete(session.token, job.id);
    await _fetchRequests();
    _toast("Job marked complete.");
  }

  Future<void> _launchCall(String phone) async {
    final uri = Uri(scheme: "tel", path: phone);
    if (!await launchUrl(uri)) {
      _toast("Could not open dialer.", error: true);
    }
  }

  Future<void> _launchSms(String phone) async {
    final uri = Uri(scheme: "sms", path: phone);
    if (!await launchUrl(uri)) {
      _toast("Could not open messaging app.", error: true);
    }
  }

  Future<void> _openJobDetails(JobRequest job) async {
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
              Text("Active job details", style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Text("Job: ${job.aiSummary ?? job.job}"),
              Text("Status: ${job.status.toUpperCase()}"),
              Text("Budget: ${job.acceptedPrice != null ? "Rs ${job.acceptedPrice}" : "Pending"}"),
              Text("Estimated time: ${job.acceptedTime ?? "Pending"}"),
              Text("Handyman phone: ${job.handymanPhone?.isNotEmpty == true ? job.handymanPhone : "Will appear after acceptance"}"),
              if (job.handymanPhone?.isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _launchCall(job.handymanPhone!),
                        icon: const Icon(Icons.call),
                        label: const Text("Call"),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _launchSms(job.handymanPhone!),
                        icon: const Icon(Icons.sms_outlined),
                        label: const Text("Text"),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Text(
                "Only one assigned job is allowed at a time. Complete this job to post a new one.",
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: const Color(0xFF475569)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _reviewHandyman(JobRequest job) async {
    final session = context.read<AuthController>().session!;
    if (job.handymanId == null || job.handymanId!.isEmpty) {
      _toast("Handyman not found for this job.", error: true);
      return;
    }
    final rating = ValueNotifier<int>(5);
    final comment = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text("Review handyman"),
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
                  toHandyman: true,
                  targetId: job.handymanId!,
                  senderId: session.id,
                  rating: rating.value,
                  comment: comment.text.trim(),
                );
                await _api.markReviewed(session.token, job.id, byClient: true);
                if (ctx.mounted) Navigator.pop(ctx);
                await _fetchRequests();
                _toast("Review submitted.");
              },
              child: const Text("Submit"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthController>();
    final currentRequests = _requests.where((e) => e.status != "completed").toList();
    final completedRequests = _requests.where((e) => e.status == "completed").toList();
    final assigned = currentRequests.where((e) => e.status == "assigned").toList();
    final focusJob = assigned.isNotEmpty ? assigned.first : (currentRequests.isNotEmpty ? currentRequests.first : null);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("FixUp", style: TextStyle(fontWeight: FontWeight.w700)),
            Text("Client dashboard", style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        actions: [IconButton(onPressed: auth.logout, icon: const Icon(Icons.logout))],
      ),
      body: Column(
        children: [
          if (focusJob != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: ActiveJobBanner(
                job: focusJob,
                title: focusJob.status == "assigned" ? "Active job in progress" : "Waiting for bids",
                onOpen: () => _openJobDetails(focusJob),
              ),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _tab == 0
                  ? _ClientRequestsTab(
                      selectedCity: _selectedCity,
                      cities: cities,
                      onCityChanged: (v) => setState(() => _selectedCity = v),
                      textController: _requestText,
                      voiceText: _voiceText,
                      activeRequests: currentRequests,
                      completedRequests: completedRequests,
                      loading: _loading,
                      postingText: _postingText,
                      postingVoice: _postingVoice,
                      listening: _listening,
                      onRefresh: _fetchRequests,
                      onCreateText: _createByText,
                      onCreateAudio: _createByVoice,
                      onOpenOffers: _openOffers,
                      onComplete: _complete,
                      onReview: _reviewHandyman,
                    )
                  : const ProfileScreen(),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.work_history), label: "Requests"),
          NavigationDestination(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}

class _ClientRequestsTab extends StatelessWidget {
  const _ClientRequestsTab({
    required this.selectedCity,
    required this.cities,
    required this.onCityChanged,
    required this.textController,
    required this.voiceText,
    required this.activeRequests,
    required this.completedRequests,
    required this.loading,
    required this.postingText,
    required this.postingVoice,
    required this.listening,
    required this.onRefresh,
    required this.onCreateText,
    required this.onCreateAudio,
    required this.onOpenOffers,
    required this.onComplete,
    required this.onReview,
  });

  final String selectedCity;
  final List<String> cities;
  final ValueChanged<String> onCityChanged;
  final TextEditingController textController;
  final String voiceText;
  final List<JobRequest> activeRequests;
  final List<JobRequest> completedRequests;
  final bool loading;
  final bool postingText;
  final bool postingVoice;
  final bool listening;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onCreateText;
  final Future<void> Function() onCreateAudio;
  final Future<void> Function(JobRequest job) onOpenOffers;
  final Future<void> Function(JobRequest job) onComplete;
  final Future<void> Function(JobRequest job) onReview;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Colors.white, Color(0xFFEFF6FF)]),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFDDE7FF)),
              boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 16, offset: Offset(0, 8))],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Book a trusted handyman",
                    style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w700, fontSize: 18),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedCity,
                    decoration: const InputDecoration(labelText: "Choose location (city)"),
                    items: cities.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) => v != null ? onCityChanged(v) : null,
                  ),
                  const SizedBox(height: 10),
                  CityMapPreview(city: selectedCity),
                  const SizedBox(height: 10),
                  TextField(
                    controller: textController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: "Describe your issue",
                      hintText: "e.g. Water leakage under kitchen sink",
                    ),
                  ),
                  if (voiceText.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text("Voice transcript: $voiceText", style: const TextStyle(color: Color(0xFF334155))),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFBBF24), foregroundColor: Colors.black87),
                        onPressed: postingText || postingVoice ? null : onCreateText,
                        icon: postingText
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.auto_fix_high),
                        label: Text(postingText ? "Posting..." : "Post with AI text"),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1D4ED8),
                          side: const BorderSide(color: Color(0xFF93C5FD)),
                          backgroundColor: const Color(0xFFF8FBFF),
                        ),
                        onPressed: postingText || postingVoice ? null : onCreateAudio,
                        icon: Icon(listening ? Icons.stop_circle_outlined : Icons.mic_none),
                        label: Text(
                          listening
                              ? "Stop & review"
                              : (postingVoice ? "Analyzing..." : "Post with voice"),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text("Your requests", style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            child: loading
                ? const Center(
                    key: ValueKey("loading"),
                    child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()),
                  )
                : activeRequests.isEmpty
                    ? const Card(
                        key: ValueKey("empty"),
                        child: Padding(
                          padding: EdgeInsets.all(14),
                          child: Text("No active requests. Start by posting your first request."),
                        ),
                      )
                    : Column(
                        key: const ValueKey("list"),
                        children: activeRequests
                            .map(
                              (request) => AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                margin: const EdgeInsets.only(bottom: 10),
                                child: Card(
                                  child: ListTile(
                                    title: Row(
                                      children: [
                                        Expanded(child: Text(request.aiCategory ?? "General")),
                                        StatusChip(status: request.status),
                                      ],
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        request.status == "assigned"
                                            ? "${request.aiSummary ?? request.job}\n"
                                                "Amount: ${request.acceptedPrice != null ? "Rs ${request.acceptedPrice}" : "Pending"} • "
                                                "Handyman: ${request.handymanPhone?.isNotEmpty == true ? request.handymanPhone : "Hidden"}"
                                            : (request.aiSummary ?? request.job),
                                      ),
                                    ),
                                    isThreeLine: true,
                                    trailing: Wrap(
                                      spacing: 8,
                                      children: [
                                        if (request.status == "open")
                                          OutlinedButton(onPressed: () => onOpenOffers(request), child: const Text("View bids")),
                                        if (request.status == "assigned")
                                          FilledButton(onPressed: () => onComplete(request), child: const Text("Complete")),
                                        if (request.status == "completed" && !request.reviewedByClient)
                                          FilledButton.tonal(
                                            onPressed: request.handymanId == null ? null : () => onReview(request),
                                            child: const Text("Review"),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
          ),
          const SizedBox(height: 14),
          Text(
            "Completed jobs",
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (completedRequests.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text("No completed jobs yet."),
              ),
            ),
          ...completedRequests.map(
            (request) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Row(
                  children: [
                    Expanded(child: Text(request.aiCategory ?? "General")),
                    StatusChip(status: request.status),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(request.aiSummary ?? request.job),
                ),
                trailing: !request.reviewedByClient
                    ? FilledButton.tonal(
                        onPressed: request.handymanId == null ? null : () => onReview(request),
                        child: const Text("Review"),
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

