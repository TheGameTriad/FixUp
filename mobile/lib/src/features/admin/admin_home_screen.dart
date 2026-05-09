import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/theme.dart';
import 'admin_analytics_tab.dart';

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
      if (mounted) setState(() { _clients = clients; _handymen = handymen; });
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
      builder: (ctx) => StatefulBuilder(
        builder: (ctx2, setLocal) => Container(
          decoration: BoxDecoration(
            color: ctx2.surfColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: ctx2.sheetShadow,
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(color: ctx2.borderColor, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 14),
              Text("Manage reviews", style: Theme.of(ctx2).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700, color: ctx2.textPrimary)),
              const SizedBox(height: 10),
              if (localReviews.isEmpty)
                Text("No reviews to manage.", style: TextStyle(color: ctx2.textTertiary, fontSize: 14)),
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
                      return _AdminReviewTile(
                        rating: rating,
                        comment: comment,
                        busy: _reviewActionBusy || reviewId.isEmpty,
                        onDelete: () async {
                          setLocal(() => _reviewActionBusy = true);
                          try {
                            await _api.adminDeleteReview(session.token, reviewId);
                            localReviews.removeWhere((r) => r["_id"]?.toString() == reviewId);
                            setLocal(() {});
                            await _load();
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("Review deleted.")));
                          } finally {
                            if (ctx2.mounted) setLocal(() => _reviewActionBusy = false);
                          }
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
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
              color: ctx2.surfColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: ctx2.sheetShadow,
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: ctx2.borderColor, borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  handyman ? "Handyman details" : "Client details",
                  style: Theme.of(ctx2).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700, color: ctx2.textPrimary),
                ),
                const SizedBox(height: 14),
                _DetailLine(label: "Name", value: "${details["firstName"] ?? ""} ${details["lastName"] ?? ""}".trim()),
                _DetailLine(label: "Email", value: details["email"]?.toString() ?? "-"),
                _DetailLine(label: "Phone", value: details["phoneNumber"]?.toString() ?? "-"),
                _DetailLine(label: handyman ? "Area" : "Address",
                    value: (handyman ? details["area"] : details["address"])?.toString() ?? "-"),
                if (handyman) _DetailLine(label: "Profession", value: details["profession"]?.toString() ?? "-"),
                const SizedBox(height: 16),
                Text("Reviews", style: Theme.of(ctx2).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700, color: ctx2.textPrimary)),
                const SizedBox(height: 8),
                Expanded(
                  child: localReviews.isEmpty
                      ? Center(child: Text("No reviews available",
                          style: TextStyle(color: ctx2.textTertiary, fontSize: 14)))
                      : ListView.builder(
                          itemCount: localReviews.length,
                          itemBuilder: (_, i) {
                            final review = localReviews[i];
                            final reviewId = review["_id"]?.toString() ?? "";
                            final rating = review["rating"]?.toString() ?? "-";
                            final comment = review["comment"]?.toString() ?? "";
                            return _AdminReviewTile(
                              rating: rating,
                              comment: comment,
                              busy: _reviewActionBusy || reviewId.isEmpty,
                              onDelete: () async {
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
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text("FixUp Admin",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        actions: [
          IconButton(
            onPressed: auth.logout,
            icon: Icon(Icons.logout_rounded, color: context.textSecondary),
            tooltip: "Log out",
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: context.primaryColor,
        child: IndexedStack(
          index: _tab,
          children: [
            _UsersListTab(
              key: ValueKey("clients-$_tab"),
              loading: _loading,
              users: _clients,
              empty: "No clients registered yet",
              onDelete: (id) => _delete(handyman: false, userId: id),
              onManageReviews: _openReviewsManager,
              onOpenDetails: (id) => _openUserDetails(handyman: false, userId: id),
            ),
            _UsersListTab(
              key: ValueKey("handymen-$_tab"),
              loading: _loading,
              users: _handymen,
              empty: "No handymen registered yet",
              onDelete: (id) => _delete(handyman: true, userId: id),
              onManageReviews: _openReviewsManager,
              onOpenDetails: (id) => _openUserDetails(handyman: true, userId: id),
            ),
            const AdminAnalyticsTab(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.groups_rounded), label: "Clients"),
          NavigationDestination(icon: Icon(Icons.handyman_rounded), label: "Handymen"),
          NavigationDestination(icon: Icon(Icons.analytics_rounded), label: "Analytics"),
        ],
      ),
    );
  }
}

// ── User list tab ─────────────────────────────────────────────────────────────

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
    if (loading) {
      return Center(child: CircularProgressIndicator(color: context.primaryColor));
    }
    if (users.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_off_rounded, size: 48, color: context.textTertiary),
            const SizedBox(height: 12),
            Text(empty, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: context.textSecondary)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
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
        final initials = _initials(first, last);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: context.surfColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.borderColor, width: 0.8),
            boxShadow: context.cardSmShadow,
          ),
          child: InkWell(
            onTap: id.isEmpty ? null : () => onOpenDetails(id),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  // Avatar
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      color: context.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(initials, style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700,
                        color: context.primaryColor,
                      )),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("$first $last".trim(),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textPrimary),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Text(email,
                          style: TextStyle(fontSize: 12, color: context.textTertiary),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Text("${reviews.length} review${reviews.length == 1 ? '' : 's'}",
                          style: TextStyle(fontSize: 11, color: context.textTertiary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Actions
                  _AdminIconBtn(
                    icon: Icons.rate_review_outlined,
                    tooltip: "Manage reviews",
                    color: context.primaryColor,
                    onTap: () => onManageReviews(reviews),
                  ),
                  const SizedBox(width: 4),
                  _AdminIconBtn(
                    icon: Icons.delete_outline_rounded,
                    tooltip: "Delete user",
                    color: AppColors.error,
                    onTap: () => onDelete(id),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static String _initials(String first, String last) {
    final f = first.isNotEmpty ? first[0].toUpperCase() : '';
    final l = last.isNotEmpty ? last[0].toUpperCase() : '';
    return '$f$l'.isEmpty ? 'U' : '$f$l';
  }
}

// ── Shared sub-widgets ────────────────────────────────────────────────────────

class _AdminIconBtn extends StatelessWidget {
  const _AdminIconBtn({required this.icon, required this.color, required this.onTap, this.tooltip});
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }
}

class _AdminReviewTile extends StatelessWidget {
  const _AdminReviewTile({
    required this.rating,
    required this.comment,
    required this.busy,
    required this.onDelete,
  });
  final String rating, comment;
  final bool busy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: context.bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor, width: 0.8),
      ),
      child: Row(
        children: [
          Icon(Icons.star_rounded, size: 16, color: AppColors.secondary),
          const SizedBox(width: 6),
          Text("$rating/5", style: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary)),
          const SizedBox(width: 10),
          Expanded(child: Text(
            comment.isEmpty ? "No comment" : comment,
            style: TextStyle(fontSize: 12, color: context.textSecondary),
            maxLines: 2, overflow: TextOverflow.ellipsis,
          )),
          const SizedBox(width: 6),
          _AdminIconBtn(
            icon: Icons.delete_outline_rounded,
            color: AppColors.error,
            onTap: busy ? () {} : onDelete,
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: context.textTertiary)),
          ),
          Expanded(child: Text(value, style: TextStyle(
            fontSize: 13, color: context.textPrimary, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}
