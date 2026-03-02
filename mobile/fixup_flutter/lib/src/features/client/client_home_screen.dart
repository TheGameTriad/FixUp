import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/models.dart';
import '../../core/socket_controller.dart';
import '../../widgets/active_job_banner.dart';
import '../profile/profile_screen.dart';

class ClientHomeScreen extends StatefulWidget {
  const ClientHomeScreen({super.key});

  @override
  State<ClientHomeScreen> createState() => _ClientHomeScreenState();
}

class _ClientHomeScreenState extends State<ClientHomeScreen> {
  final _api = ApiClient();
  final _requestText = TextEditingController();
  final _area = TextEditingController();
  int _tab = 0;
  bool _loading = false;
  List<JobRequest> _requests = const [];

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

  Future<void> _createByText() async {
    final session = context.read<AuthController>().session!;
    try {
      await _api.createRequestFromText(
        token: session.token,
        clientId: session.id,
        text: _requestText.text.trim(),
        area: _area.text.trim(),
      );
      _requestText.clear();
      await _fetchRequests();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Request posted")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _createByAudio() async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Voice capture is temporarily disabled on this Windows setup. Use text request for now."),
      ),
    );
  }

  Future<void> _openOffers(JobRequest job) async {
    final session = context.read<AuthController>().session!;
    try {
      final offers = await _api.offersForJob(job.id, session.token);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ListView(
                children: [
                  Text("Offers", style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  if (offers.isEmpty) const Text("No offers yet."),
                  for (final offer in offers)
                    Card(
                      child: ListTile(
                        title: Text("${offer.handymanName ?? "Handyman"} - Rs ${offer.price}"),
                        subtitle: Text("${offer.estimatedTime}\n${offer.message}"),
                        isThreeLine: true,
                        trailing: FilledButton(
                          onPressed: () async {
                            await _api.acceptOffer(session.token, offer.id, job.id);
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _fetchRequests();
                          },
                          child: const Text("Accept"),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _complete(JobRequest job) async {
    final session = context.read<AuthController>().session!;
    await _api.markComplete(session.token, job.id);
    await _fetchRequests();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthController>();
    final active = _requests.where((e) => e.isActive).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text("FixUp Client"),
        actions: [
          IconButton(
            onPressed: () => auth.logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          if (active.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: ActiveJobBanner(
                job: active.first,
                title: "Active job in progress",
                onOpen: () => setState(() => _tab = 0),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                _ClientRequestsTab(
                  areaController: _area,
                  textController: _requestText,
                  requests: _requests,
                  loading: _loading,
                  onRefresh: _fetchRequests,
                  onCreateText: _createByText,
                  onCreateAudio: _createByAudio,
                  onOpenOffers: _openOffers,
                  onComplete: _complete,
                ),
                const ProfileScreen(),
              ],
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
    required this.areaController,
    required this.textController,
    required this.requests,
    required this.loading,
    required this.onRefresh,
    required this.onCreateText,
    required this.onCreateAudio,
    required this.onOpenOffers,
    required this.onComplete,
  });

  final TextEditingController areaController;
  final TextEditingController textController;
  final List<JobRequest> requests;
  final bool loading;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onCreateText;
  final Future<void> Function() onCreateAudio;
  final Future<void> Function(JobRequest job) onOpenOffers;
  final Future<void> Function(JobRequest job) onComplete;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Create request", style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: textController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: "Describe your issue",
                      hintText: "My kitchen sink is leaking...",
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: areaController, decoration: const InputDecoration(labelText: "Area / Address")),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton(onPressed: onCreateText, child: const Text("Post with AI text")),
                      OutlinedButton.icon(
                        onPressed: onCreateAudio,
                        icon: const Icon(Icons.mic),
                        label: const Text("Post with voice"),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text("Your requests", style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (loading) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
          if (!loading && requests.isEmpty) const Text("No requests yet."),
          for (final request in requests)
            Card(
              child: ListTile(
                title: Text(request.aiCategory ?? "General"),
                subtitle: Text("${request.status.toUpperCase()}\n${request.aiSummary ?? request.job}"),
                isThreeLine: true,
                trailing: Wrap(
                  spacing: 8,
                  children: [
                    if (request.status == "open")
                      OutlinedButton(
                        onPressed: () => onOpenOffers(request),
                        child: const Text("Offers"),
                      ),
                    if (request.status == "assigned")
                      FilledButton(
                        onPressed: () => onComplete(request),
                        child: const Text("Complete"),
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

