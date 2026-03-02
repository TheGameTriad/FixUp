import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final _api = ApiClient();
  int _tab = 0;
  bool _loading = false;
  bool _reviewActionBusy = false;
  List<Map<String, dynamic>> _clients = const [];
  List<Map<String, dynamic>> _handymen = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final session = context.read<AuthController>().session!;
    setState(() => _loading = true);
    try {
      final clients = await _api.adminClients(session.token);
      final handymen = await _api.adminHandymen(session.token);
      if (mounted) {
        setState(() {
          _clients = clients;
          _handymen = handymen;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete({required bool handyman, required String userId}) async {
    final session = context.read<AuthController>().session!;
    await _api.adminDelete(session.token, handyman: handyman, userId: userId);
    await _load();
  }

  Future<void> _openReviewsManager(List<Map<String, dynamic>> reviews) async {
    final session = context.read<AuthController>().session!;
    final localReviews = List<Map<String, dynamic>>.from(reviews);
    await showModalBottomSheet<void>(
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
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Manage reviews", style: Theme.of(ctx2).textTheme.titleLarge),
                  const SizedBox(height: 10),
                  if (localReviews.isEmpty) const Text("No reviews to manage."),
                  if (localReviews.isNotEmpty)
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: localReviews.length,
                        itemBuilder: (_, i) {
                          final review = localReviews[i];
                          final reviewId = review["_id"]?.toString() ?? "";
                          final rating = review["rating"]?.toString() ?? "-";
                          final comment = review["comment"]?.toString() ?? "";
                          return Card(
                            child: ListTile(
                              title: Text("Rating: $rating/5"),
                              subtitle: Text(comment.isEmpty ? "No comment" : comment),
                              trailing: IconButton(
                                onPressed: _reviewActionBusy || reviewId.isEmpty
                                    ? null
                                    : () async {
                                        setLocal(() => _reviewActionBusy = true);
                                        try {
                                          await _api.adminDeleteReview(session.token, reviewId);
                                          localReviews.removeWhere((r) => r["_id"]?.toString() == reviewId);
                                          setLocal(() {});
                                          await _load();
                                          if (mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text("Review deleted.")),
                                            );
                                          }
                                        } finally {
                                          if (ctx2.mounted) setLocal(() => _reviewActionBusy = false);
                                        }
                                      },
                                icon: const Icon(Icons.delete_forever, color: Colors.red),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openUserDetails({required bool handyman, required String userId}) async {
    final session = context.read<AuthController>().session!;
    final details = handyman
        ? await _api.adminHandymanDetails(session.token, userId)
        : await _api.adminClientDetails(session.token, userId);
    if (!mounted) return;

    final localReviews = (details["reviews"] is List)
        ? (details["reviews"] as List).whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx2, setLocal) => FractionallySizedBox(
          heightFactor: 0.82,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(ctx2).colorScheme.surface,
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
                const SizedBox(height: 10),
                Text(
                  handyman ? "Handyman details" : "Client details",
                  style: Theme.of(ctx2).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Text("Name: ${details["firstName"] ?? ""} ${details["lastName"] ?? ""}".trim()),
                Text("Email: ${details["email"] ?? "-"}"),
                Text("Phone: ${details["phoneNumber"] ?? "-"}"),
                Text("City: ${handyman ? (details["area"] ?? "-") : (details["address"] ?? "-")}"),
                if (handyman) Text("Profession: ${details["profession"] ?? "-"}"),
                const SizedBox(height: 12),
                Text("Reviews", style: Theme.of(ctx2).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Expanded(
                  child: localReviews.isEmpty
                      ? const Center(child: Text("No reviews available"))
                      : ListView.builder(
                          itemCount: localReviews.length,
                          itemBuilder: (_, i) {
                            final review = localReviews[i];
                            final reviewId = review["_id"]?.toString() ?? "";
                            final rating = review["rating"]?.toString() ?? "-";
                            final comment = review["comment"]?.toString() ?? "";
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text("Rating: $rating/5"),
                                subtitle: Text(comment.isEmpty ? "No comment" : comment),
                                trailing: IconButton(
                                  onPressed: _reviewActionBusy || reviewId.isEmpty
                                      ? null
                                      : () async {
                                          setLocal(() => _reviewActionBusy = true);
                                          try {
                                            await _api.adminDeleteReview(session.token, reviewId);
                                            localReviews.removeWhere((r) => r["_id"]?.toString() == reviewId);
                                            setLocal(() {});
                                            await _load();
                                          } finally {
                                            if (ctx2.mounted) setLocal(() => _reviewActionBusy = false);
                                          }
                                        },
                                  icon: const Icon(Icons.delete_forever, color: Colors.red),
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthController>();
    return Scaffold(
      appBar: AppBar(
        title: const Text("FixUp Admin"),
        actions: [
          IconButton(onPressed: auth.logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFEFF6FF), Color(0xFFFFFFFF)],
            ),
          ),
          child: IndexedStack(
            index: _tab,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: _UsersListTab(
                  key: ValueKey("clients-$_tab"),
                  loading: _loading,
                  users: _clients,
                  empty: "No clients",
                  onDelete: (id) => _delete(handyman: false, userId: id),
                  onManageReviews: _openReviewsManager,
                  onOpenDetails: (id) => _openUserDetails(handyman: false, userId: id),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: _UsersListTab(
                  key: ValueKey("handymen-$_tab"),
                  loading: _loading,
                  users: _handymen,
                  empty: "No handymen",
                  onDelete: (id) => _delete(handyman: true, userId: id),
                  onManageReviews: _openReviewsManager,
                  onOpenDetails: (id) => _openUserDetails(handyman: true, userId: id),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.groups), label: "Clients"),
          NavigationDestination(icon: Icon(Icons.handyman), label: "Handymen"),
        ],
      ),
    );
  }
}

class _UsersListTab extends StatelessWidget {
  const _UsersListTab({
    super.key,
    required this.loading,
    required this.users,
    required this.empty,
    required this.onDelete,
    required this.onManageReviews,
    required this.onOpenDetails,
  });

  final bool loading;
  final List<Map<String, dynamic>> users;
  final String empty;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function(List<Map<String, dynamic>> reviews) onManageReviews;
  final Future<void> Function(String userId) onOpenDetails;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (users.isEmpty) return Center(child: Text(empty));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: users.length,
      itemBuilder: (_, i) {
        final user = users[i];
        final id = user["_id"]?.toString() ?? "";
        final first = user["firstName"]?.toString() ?? "";
        final last = user["lastName"]?.toString() ?? "";
        final email = user["email"]?.toString() ?? "";
        final reviewsRaw = user["reviews"];
        final reviews = reviewsRaw is List
            ? reviewsRaw.whereType<Map<String, dynamic>>().toList()
            : <Map<String, dynamic>>[];
        return Card(
          child: ListTile(
            onTap: id.isEmpty ? null : () => onOpenDetails(id),
            title: Text("$first $last".trim()),
            subtitle: Text("$email\nReviews: ${reviews.length}"),
            isThreeLine: true,
            trailing: Wrap(
              spacing: 6,
              children: [
                IconButton(
                  tooltip: "Manage reviews",
                  onPressed: () => onManageReviews(reviews),
                  icon: const Icon(Icons.reviews_outlined),
                ),
                IconButton(
                  onPressed: () => onDelete(id),
                  icon: const Icon(Icons.delete_forever),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

