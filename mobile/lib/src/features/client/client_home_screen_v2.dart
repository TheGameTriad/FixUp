import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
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

const _kCategories = ["Plumber", "Electrician", "Carpenter", "Painter", "AC Technician"];

class ClientHomeScreenV2 extends StatefulWidget {
  const ClientHomeScreenV2({super.key});

  @override
  State<ClientHomeScreenV2> createState() => _ClientHomeScreenV2State();
}

class _ClientHomeScreenV2State extends State<ClientHomeScreenV2> {
  static const cities = [
    "Islamabad", "Rawalpindi", "Lahore", "Karachi", "Peshawar", "Faisalabad",
  ];

  final _api = ApiClient();
  final _requestText = TextEditingController();

  int _tab = 0;
  bool _loading = false;
  bool _postingText = false;
  bool _locating = false;
  String _selectedCity = cities.first;
  double? _lat;
  double? _lng;
  String? _gpsAddress;
  List<JobRequest> _requests = const [];

  bool get _busy => _postingText || _locating;

  String get _encodedArea {
    if (_lat != null && _lng != null && _gpsAddress != null) {
      return "$_gpsAddress||$_lat,$_lng";
    }
    return _selectedCity;
  }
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

  Future<void> _getExactLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _toast("GPS is disabled. Please enable location services.", error: true);
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _toast("Location permission denied.", error: true);
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        _toast("Location permission permanently denied. Enable it in app settings.", error: true);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final address = await _api.reverseGeocode(pos.latitude, pos.longitude)
          ?? "${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}";
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _gpsAddress = address;
      });
      _toast("Location: $address");
    } catch (e) {
      if (mounted) _toast("Could not get location.", error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _clearLocation() {
    setState(() { _lat = null; _lng = null; _gpsAddress = null; });
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? AppColors.error : null,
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
      final aiData = await _api.analyzeText(token: session.token, text: text);
      if (!mounted) return;
      setState(() => _postingText = false);

      final result = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => _TextReviewSheet(
          api: _api,
          token: session.token,
          clientId: session.id,
          initialLat: _lat,
          initialLng: _lng,
          initialGpsAddress: _gpsAddress,
          rawInput: text,
          aiData: aiData,
        ),
      );
      if (result == "posted" && mounted) {
        _requestText.clear();
        await _fetchRequests();
        _toast("Job request posted.");
      }
    } catch (e) {
      if (mounted) _toast(e.toString().replaceFirst("Exception: ", ""), error: true);
    } finally {
      if (mounted) setState(() => _postingText = false);
    }
  }

  Future<void> _showVoiceSheet() async {
    if (_hasAssignedJob) {
      _toast("Please complete your active job before posting a new one.", error: true);
      return;
    }
    final session = context.read<AuthController>().session!;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _VoiceRecordSheet(
        api: _api,
        token: session.token,
        clientId: session.id,
        initialLat: _lat,
        initialLng: _lng,
        initialGpsAddress: _gpsAddress,
      ),
    );
    if (result == "posted" && mounted) {
      await _fetchRequests();
      _toast("Voice request posted.");
    }
  }

  Future<void> _openOffers(JobRequest job) async {
    final session = context.read<AuthController>().session!;
    try {
      final offers = await _api.offersForJob(job.id, session.token);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
        builder: (ctx) => _OffersSheet(
          offers: offers, busy: _busy,
          onAccept: (offer) async {
            await _api.acceptOffer(session.token, offer.id, job.id);
            if (ctx.mounted) Navigator.pop(ctx);
            await _fetchRequests();
            _toast("Bid accepted.");
          },
        ),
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
    if (!await launchUrl(uri)) _toast("Could not open dialer.", error: true);
  }

  Future<void> _launchSms(String phone) async {
    final uri = Uri(scheme: "sms", path: phone);
    if (!await launchUrl(uri)) _toast("Could not open messaging app.", error: true);
  }

  Future<void> _openJobDetails(JobRequest job) async {
    await showModalBottomSheet<void>(
      context: context, backgroundColor: Colors.transparent, isScrollControlled: true,
      builder: (ctx) => _JobDetailsSheet(job: job, onCall: _launchCall, onSms: _launchSms),
    );
  }

  Future<void> _deleteRequest(JobRequest job) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete request?"),
        content: const Text(
          "This will permanently remove the job request and any bids on it. This cannot be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final session = context.read<AuthController>().session!;
    try {
      await _api.deleteRequest(session.token, job.id);
      await _fetchRequests();
      if (mounted) _toast("Request deleted.");
    } catch (e) {
      if (mounted) _toast(e.toString().replaceFirst("Exception: ", ""), error: true);
    }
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
      builder: (ctx) => _ReviewDialog(
        title: "Rate the handyman",
        rating: rating, comment: comment,
        onSubmit: () async {
          await _api.submitReview(
            token: session.token, toHandyman: true, targetId: job.handymanId!,
            senderId: session.id, rating: rating.value, comment: comment.text.trim(),
          );
          await _api.markReviewed(session.token, job.id, byClient: true);
          if (ctx.mounted) Navigator.pop(ctx);
          await _fetchRequests();
          _toast("Review submitted.");
        },
      ),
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
      backgroundColor: context.bgColor,
      drawer: const AppDrawer(),
      appBar: _ClientAppBar(name: auth.session?.firstName ?? "Client"),
      body: Column(
        children: [
          if (focusJob != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ActiveJobBanner(
                job: focusJob,
                title: focusJob.status == "assigned" ? "Active job in progress" : "Waiting for bids",
                onOpen: () => _openJobDetails(focusJob),
              ),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: _tab == 0
                  ? _ClientRequestsTab(
                      key: const ValueKey("requests"),
                      selectedCity: _selectedCity, cities: cities,
                      onCityChanged: (v) => setState(() => _selectedCity = v),
                      textController: _requestText,
                      activeRequests: currentRequests, completedRequests: completedRequests,
                      loading: _loading, postingText: _postingText,
                      locating: _locating,
                      gpsAddress: _gpsAddress, lat: _lat, lng: _lng,
                      onGetLocation: _getExactLocation,
                      onClearLocation: _clearLocation,
                      onRefresh: _fetchRequests, onCreateText: _createByText,
                      onCreateAudio: _showVoiceSheet, onOpenOffers: _openOffers,
                      onComplete: _complete, onReview: _reviewHandyman,
                      onDelete: _deleteRequest,
                    )
                  : const ProfileScreen(key: ValueKey("profile")),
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
            NavigationDestination(icon: Icon(Icons.list_alt_rounded), label: "Requests"),
            NavigationDestination(icon: Icon(Icons.person_2_rounded), label: "Profile"),
          ],
        ),
      ),
    );
  }
}

// ── App Bar ───────────────────────────────────────────────────────────────────

class _ClientAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ClientAppBar({required this.name});
  final String name;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 0,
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
          Text(
            "Hello, $name 👋",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary),
          ),
          Text(
            "FixUp Client",
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: context.textTertiary),
          ),
        ],
      ),
    );
  }
}

// ── Requests Tab ──────────────────────────────────────────────────────────────

class _ClientRequestsTab extends StatelessWidget {
  const _ClientRequestsTab({
    super.key,
    required this.selectedCity, required this.cities, required this.onCityChanged,
    required this.textController,
    required this.activeRequests, required this.completedRequests,
    required this.loading, required this.postingText,
    required this.locating,
    this.gpsAddress, this.lat, this.lng,
    required this.onGetLocation, required this.onClearLocation,
    required this.onRefresh, required this.onCreateText,
    required this.onCreateAudio, required this.onOpenOffers,
    required this.onComplete, required this.onReview,
    required this.onDelete,
  });

  final String selectedCity;
  final List<String> cities;
  final ValueChanged<String> onCityChanged;
  final TextEditingController textController;
  final List<JobRequest> activeRequests;
  final List<JobRequest> completedRequests;
  final bool loading;
  final bool postingText;
  final bool locating;
  final String? gpsAddress;
  final double? lat;
  final double? lng;
  final VoidCallback onGetLocation;
  final VoidCallback onClearLocation;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onCreateText;
  final Future<void> Function() onCreateAudio;
  final Future<void> Function(JobRequest) onOpenOffers;
  final Future<void> Function(JobRequest) onComplete;
  final Future<void> Function(JobRequest) onReview;
  final Future<void> Function(JobRequest) onDelete;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: context.primaryColor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _CreateRequestCard(
            selectedCity: selectedCity, cities: cities, onCityChanged: onCityChanged,
            textController: textController,
            postingText: postingText,
            locating: locating, gpsAddress: gpsAddress, lat: lat, lng: lng,
            onGetLocation: onGetLocation, onClearLocation: onClearLocation,
            onCreateText: onCreateText, onCreateAudio: onCreateAudio,
          ),
          const SizedBox(height: 24),
          SectionHeader(title: "Your requests", count: activeRequests.isEmpty ? null : activeRequests.length, subtitle: "Pull down to refresh"),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            child: loading
                ? const SkeletonList(key: ValueKey("loading"), count: 2)
                : activeRequests.isEmpty
                    ? EmptyState(
                        key: const ValueKey("empty"),
                        icon: Icons.inbox_rounded,
                        title: "No active requests",
                        subtitle: "Post your first job request above to get started.",
                      )
                    : Column(
                        key: const ValueKey("list"),
                        children: activeRequests.map((r) => _ClientJobCard(
                          request: r,
                          onOpenOffers: () => onOpenOffers(r),
                          onComplete: () => onComplete(r),
                          onReview: () => onReview(r),
                          onDelete: () => onDelete(r),
                        )).toList(),
                      ),
          ),
          if (!loading) ...[
            const SizedBox(height: 24),
            SectionHeader(
              title: "Completed jobs",
              count: completedRequests.isNotEmpty ? completedRequests.length : null,
            ),
            if (completedRequests.isEmpty)
              const EmptyStateInline(message: "Completed jobs will appear here.", icon: Icons.check_circle_outline_rounded)
            else
              ...completedRequests.map((r) => _ClientJobCard(
                request: r,
                onOpenOffers: () => onOpenOffers(r),
                onComplete: () => onComplete(r),
                onReview: () => onReview(r),
                onDelete: () => onDelete(r),
              )),
          ],
        ],
      ),
    );
  }
}

// ── Create Request Card ───────────────────────────────────────────────────────

class _CreateRequestCard extends StatelessWidget {
  const _CreateRequestCard({
    required this.selectedCity, required this.cities, required this.onCityChanged,
    required this.textController,
    required this.postingText,
    required this.locating,
    this.gpsAddress, this.lat, this.lng,
    required this.onGetLocation, required this.onClearLocation,
    required this.onCreateText, required this.onCreateAudio,
  });

  final String selectedCity;
  final List<String> cities;
  final ValueChanged<String> onCityChanged;
  final TextEditingController textController;
  final bool postingText, locating;
  final String? gpsAddress;
  final double? lat;
  final double? lng;
  final VoidCallback onGetLocation;
  final VoidCallback onClearLocation;
  final Future<void> Function() onCreateText;
  final Future<void> Function() onCreateAudio;

  @override
  Widget build(BuildContext context) {
    final busy = postingText || locating;
    final hasGps = lat != null && lng != null;
    return Container(
      decoration: BoxDecoration(
        color: context.bgColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: context.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header gradient — kept as decorative brand element
          Container(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            decoration: BoxDecoration(
              gradient: context.isDark
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        context.primaryColor.withValues(alpha: 0.20),
                        context.primaryColor.withValues(alpha: 0.05),
                      ],
                    )
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFEFF6FF), Color(0xFFF0FDF4)],
                    ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Row(
              children: [
                Container(
                  width: 42, height: 42,
                  decoration: BoxDecoration(color: context.primaryColor, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.handyman_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Book a Handyman", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary)),
                    Text("AI-powered matching", style: TextStyle(fontSize: 11, color: context.textTertiary, fontWeight: FontWeight.w500)),
                  ],
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!hasGps)
                  DropdownButtonFormField<String>(
                    value: selectedCity,
                    decoration: const InputDecoration(
                      labelText: "Service location",
                      prefixIcon: Icon(Icons.location_on_outlined, size: 20),
                      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    items: cities.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: busy ? null : (v) => v != null ? onCityChanged(v) : null,
                  ),
                if (hasGps)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: context.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.primaryBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.gps_fixed_rounded, size: 16, color: context.primaryColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            gpsAddress ?? "Exact GPS location",
                            style: TextStyle(fontSize: 13, color: context.primaryColor, fontWeight: FontWeight.w500),
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: busy ? null : onClearLocation,
                          child: Icon(Icons.close_rounded, size: 18, color: context.primaryColor),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: CityMapPreview(
                          city: selectedCity,
                          exactLat: lat,
                          exactLng: lng,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onGetLocation,
                    icon: locating
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location_rounded, size: 16),
                    label: Text(locating ? "Detecting location..." : hasGps ? "Update GPS location" : "Use exact GPS location"),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.primaryColor,
                      side: BorderSide(color: context.primaryBorder),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: textController, maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: "Describe your issue",
                    hintText: "e.g. Water leakage under kitchen sink",
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _ActionButton(
                        onPressed: busy ? null : onCreateText, loading: postingText,
                        icon: Icons.auto_fix_high_rounded,
                        label: postingText ? "Analyzing..." : "AI Text",
                        backgroundColor: context.primaryColor, foregroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ActionButton(
                        onPressed: busy ? null : onCreateAudio, loading: false,
                        icon: Icons.mic_none_rounded,
                        label: "Voice",
                        backgroundColor: context.primaryContainer,
                        foregroundColor: context.primaryColor,
                        borderColor: context.primaryBorder,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon, required this.label,
    required this.backgroundColor, required this.foregroundColor,
    this.onPressed, this.loading = false, this.borderColor,
  });
  final IconData icon;
  final String label;
  final Color backgroundColor, foregroundColor;
  final VoidCallback? onPressed;
  final bool loading;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: onPressed == null ? context.borderColor : backgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: borderColor != null ? Border.all(color: borderColor!, width: 1.2) : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: foregroundColor))
            else
              Icon(icon, size: 16, color: onPressed == null ? context.textTertiary : foregroundColor),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: onPressed == null ? context.textTertiary : foregroundColor)),
          ],
        ),
      ),
    );
  }
}

// ── Client Job Card ───────────────────────────────────────────────────────────

class _ClientJobCard extends StatelessWidget {
  const _ClientJobCard({required this.request, required this.onOpenOffers, required this.onComplete, required this.onReview, required this.onDelete});

  final JobRequest request;
  final VoidCallback onOpenOffers, onComplete, onReview, onDelete;

  static const Map<String, IconData> _icons = {
    "electrician": Icons.bolt_rounded,
    "plumber": Icons.plumbing_rounded,
    "carpenter": Icons.carpenter,
    "painter": Icons.format_paint_rounded,
    "ac technician": Icons.ac_unit_rounded,
    "general handyman": Icons.handyman_rounded,
    "other": Icons.build_rounded,
  };

  IconData _icon(String? cat) => _icons[cat?.toLowerCase() ?? ""] ?? Icons.build_rounded;

  @override
  Widget build(BuildContext context) {
    final category = request.aiCategory ?? "General";
    final summary = request.aiSummary ?? request.job;
    final isAssigned = request.status == "assigned";
    final isCompleted = request.status == "completed";

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: context.bgColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: context.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: context.bgColor,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: context.cardSmShadow,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_icon(category), size: 13, color: context.primaryColor),
                      const SizedBox(width: 5),
                      Text(category, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.primaryColor)),
                    ],
                  ),
                ),
                const Spacer(),
                StatusChip(status: request.status),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Text(
              summary, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.textPrimary, height: 1.4),
            ),
          ),
          if (isAssigned && request.acceptedPrice != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Wrap(
                spacing: 8,
                children: [
                  _InfoChip(icon: Icons.payments_outlined, label: "Rs ${request.acceptedPrice}"),
                  if (request.acceptedTime != null)
                    _InfoChip(icon: Icons.schedule_rounded, label: request.acceptedTime!),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Divider(height: 1, color: context.borderColor),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                if (!isCompleted)
                  Text(
                    isAssigned ? "Handyman assigned" : "Open for bids",
                    style: TextStyle(fontSize: 12, color: context.textTertiary, fontWeight: FontWeight.w500),
                  ),
                const Spacer(),
                if (request.status == "open") ...[
                  _CardAction(label: "View bids", icon: Icons.local_offer_rounded, onTap: onOpenOffers, style: _CardActionStyle.outlined),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: onDelete,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: context.bgColor,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: context.cardSmShadow,
                      ),
                      child: const Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.error),
                    ),
                  ),
                ],
                if (isAssigned)
                  _CardAction(label: "Complete", icon: Icons.check_rounded, onTap: onComplete, style: _CardActionStyle.filled),
                if (isCompleted && !request.reviewedByClient)
                  _CardAction(label: "Leave review", icon: Icons.star_outline_rounded, onTap: request.handymanId == null ? null : onReview, style: _CardActionStyle.tonal),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: context.bgColor,
        borderRadius: BorderRadius.circular(8),
        boxShadow: context.cardSmShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: context.textTertiary),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.textSecondary)),
        ],
      ),
    );
  }
}

enum _CardActionStyle { filled, outlined, tonal }

class _CardAction extends StatelessWidget {
  const _CardAction({required this.label, required this.icon, required this.style, this.onTap});
  final String label;
  final IconData icon;
  final _CardActionStyle style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Color bg; Color fg;
    List<BoxShadow> shadows;
    switch (style) {
      case _CardActionStyle.filled:
        bg = context.primaryColor; fg = Colors.white;
        shadows = context.buttonShadow;
        break;
      case _CardActionStyle.tonal:
        bg = context.primaryContainer; fg = context.primaryColor;
        shadows = context.cardSmShadow;
        break;
      case _CardActionStyle.outlined:
        bg = context.bgColor; fg = context.primaryColor;
        shadows = context.cardSmShadow;
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          boxShadow: shadows,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
          ],
        ),
      ),
    );
  }
}

// ── Offers Sheet ──────────────────────────────────────────────────────────────

class _OffersSheet extends StatelessWidget {
  const _OffersSheet({required this.offers, required this.busy, required this.onAccept});
  final List<Offer> offers;
  final bool busy;
  final Future<void> Function(Offer) onAccept;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.72, minChildSize: 0.4, maxChildSize: 0.92,
      builder: (ctx, sc) => Container(
        decoration: BoxDecoration(
          color: context.bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: context.sheetShadow,
        ),
        child: Column(
          children: [
            const _SheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Bids for your job", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: context.textPrimary)),
                  Text("${offers.length} bid${offers.length == 1 ? '' : 's'} • Choose the best offer", style: TextStyle(fontSize: 12, color: context.textTertiary)),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: offers.isEmpty
                  ? const EmptyState(icon: Icons.hourglass_empty_rounded, title: "No bids yet", subtitle: "Handymen haven't submitted bids yet.")
                  : ListView.builder(
                      controller: sc,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: offers.length,
                      itemBuilder: (_, i) => _OfferCard(offer: offers[i], busy: busy, onAccept: () => onAccept(offers[i])),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, required this.busy, required this.onAccept});
  final Offer offer;
  final bool busy;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final initials = (offer.handymanName ?? "H").trim().split(" ").take(2).map((s) => s.isNotEmpty ? s[0].toUpperCase() : "").join();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: context.bgColor, borderRadius: BorderRadius.circular(18), boxShadow: context.cardShadow),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22, backgroundColor: context.primaryContainer,
                  child: Text(initials.isEmpty ? "H" : initials, style: TextStyle(color: context.primaryColor, fontWeight: FontWeight.w700, fontSize: 14)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(offer.handymanName ?? "Handyman", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary)),
                    Text("Verified handyman", style: TextStyle(fontSize: 11, color: context.textTertiary)),
                  ],
                )),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _BidChip(icon: Icons.payments_rounded, label: "Rs ${offer.price}", color: context.successColor, bgColor: context.successContainer),
                const SizedBox(width: 8),
                _BidChip(icon: Icons.schedule_rounded, label: offer.estimatedTime, color: context.warningColor, bgColor: context.warningContainer),
              ],
            ),
            if (offer.message.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.bgColor,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: context.cardSmShadow,
                ),
                child: Text(offer.message, style: TextStyle(fontSize: 13, color: context.textSecondary, height: 1.4)),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy ? null : onAccept,
                icon: const Icon(Icons.check_circle_rounded, size: 16),
                label: const Text("Accept this bid"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BidChip extends StatelessWidget {
  const _BidChip({required this.icon, required this.label, required this.color, required this.bgColor});
  final IconData icon;
  final String label;
  final Color color, bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

// ── Job Details Sheet ─────────────────────────────────────────────────────────

class _JobDetailsSheet extends StatelessWidget {
  const _JobDetailsSheet({required this.job, required this.onCall, required this.onSms});
  final JobRequest job;
  final Future<void> Function(String) onCall;
  final Future<void> Function(String) onSms;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.65,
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
            Text("Job details", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: context.textPrimary)),
            const SizedBox(height: 16),
            _DetailRow(icon: Icons.work_outline_rounded, label: "Job", value: job.aiSummary ?? job.job),
            _DetailRow(icon: Icons.info_outline_rounded, label: "Status", value: job.status.toUpperCase()),
            _DetailRow(icon: Icons.payments_outlined, label: "Budget", value: job.acceptedPrice != null ? "Rs ${job.acceptedPrice}" : "Pending"),
            _DetailRow(icon: Icons.schedule_outlined, label: "Est. time", value: job.acceptedTime ?? "Pending"),
            _DetailRow(icon: Icons.phone_outlined, label: "Handyman", value: job.handymanPhone?.isNotEmpty == true ? job.handymanPhone! : "Shown after acceptance"),
            if (job.handymanPhone?.isNotEmpty == true) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: FilledButton.icon(onPressed: () => onCall(job.handymanPhone!), icon: const Icon(Icons.call_rounded, size: 16), label: const Text("Call"))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(onPressed: () => onSms(job.handymanPhone!), icon: const Icon(Icons.sms_outlined, size: 16), label: const Text("Message"))),
                ],
              ),
            ],
            const Spacer(),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.warningContainer, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Icon(Icons.info_rounded, size: 16, color: context.warningColor),
                  const SizedBox(width: 8),
                  Expanded(child: Text("Only one assigned job at a time.", style: TextStyle(fontSize: 12, color: context.warningColor, fontWeight: FontWeight.w500))),
                ],
              ),
            ),
          ],
        ),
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

// ── Voice Record Sheet ────────────────────────────────────────────────────────

enum _VoicePhase { idle, recording, analyzing, review }

class _VoiceRecordSheet extends StatefulWidget {
  const _VoiceRecordSheet({
    required this.api,
    required this.token,
    required this.clientId,
    this.initialLat,
    this.initialLng,
    this.initialGpsAddress,
  });
  final ApiClient api;
  final String token, clientId;
  final double? initialLat, initialLng;
  final String? initialGpsAddress;

  @override
  State<_VoiceRecordSheet> createState() => _VoiceRecordSheetState();
}

class _VoiceRecordSheetState extends State<_VoiceRecordSheet>
    with SingleTickerProviderStateMixin {
  final _speech = stt.SpeechToText();
  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;

  _VoicePhase _phase = _VoicePhase.idle;
  String _transcript = "";
  String? _errorMsg;

  String _category = "";
  String _aiDetectedCategory = "";
  String _audioBase64 = "";
  String _rawInput = "";
  late TextEditingController _urduCtrl;
  double? _lat;
  double? _lng;
  String? _gpsAddress;
  bool _posting = false;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _lat = widget.initialLat;
    _lng = widget.initialLng;
    _gpsAddress = widget.initialGpsAddress;
    _urduCtrl = TextEditingController();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.18).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _urduCtrl.dispose();
    _speech.stop();
    super.dispose();
  }

  Future<void> _startRecording() async {
    final hasSpeech = await _speech.initialize();
    if (!hasSpeech) {
      setState(() => _errorMsg = "Voice recognition unavailable on this device.");
      return;
    }
    setState(() { _phase = _VoicePhase.recording; _transcript = ""; _errorMsg = null; });
    await _speech.listen(
      listenFor: const Duration(minutes: 3),
      pauseFor: const Duration(seconds: 4),
      onResult: (r) { if (mounted) setState(() => _transcript = r.recognizedWords); },
    );
  }

  Future<void> _stopAndAnalyze() async {
    await _speech.stop();
    final text = _transcript.trim();
    if (text.isEmpty) {
      setState(() { _phase = _VoicePhase.idle; _errorMsg = "No voice detected. Try again."; });
      return;
    }
    setState(() { _phase = _VoicePhase.analyzing; _errorMsg = null; });
    try {
      final aiData = await widget.api.analyzeText(token: widget.token, text: text);
      _rawInput = aiData["transcript"]?.toString().trim().isNotEmpty == true
          ? aiData["transcript"].toString() : text;
      final rawCat = aiData["category"]?.toString().trim() ?? "";
      _category = _kCategories.contains(rawCat) ? rawCat : _kCategories.first;
      _aiDetectedCategory = _category;
      _audioBase64 = aiData["audioBase64"]?.toString() ?? "";
      _urduCtrl.text = aiData["urduSummary"]?.toString().trim().isNotEmpty == true
          ? aiData["urduSummary"].toString() : text;
      if (mounted) setState(() => _phase = _VoicePhase.review);
    } catch (e) {
      if (mounted) setState(() {
        _phase = _VoicePhase.idle;
        _errorMsg = e.toString().replaceFirst("Exception: ", "");
      });
    }
  }

  Future<void> _post() async {
    if (_lat == null || _lng == null || _gpsAddress == null) return;
    setState(() => _posting = true);
    try {
      await widget.api.createRequestFromAiData(
        token: widget.token, clientId: widget.clientId,
        area: "$_gpsAddress||$_lat,$_lng",
        category: _category, urduSummary: _urduCtrl.text.trim(),
        audioBase64: _audioBase64, rawInput: _rawInput,
      );
      if (mounted) Navigator.pop(context, "posted");
    } catch (e) {
      if (mounted) setState(() {
        _posting = false;
        _errorMsg = e.toString().replaceFirst("Exception: ", "");
      });
    }
  }

  Future<void> _getLocation() async {
    setState(() { _locating = true; _errorMsg = null; });
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() => _errorMsg = "GPS is disabled. Please enable location services.");
        return;
      }
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) {
          if (mounted) setState(() => _errorMsg = "Location permission denied.");
          return;
        }
      }
      if (perm == LocationPermission.deniedForever) {
        if (mounted) setState(() => _errorMsg = "Permission permanently denied. Enable in app settings.");
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final address = await widget.api.reverseGeocode(pos.latitude, pos.longitude)
          ?? "${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}";
      if (mounted) setState(() { _lat = pos.latitude; _lng = pos.longitude; _gpsAddress = address; });
    } catch (_) {
      if (mounted) setState(() => _errorMsg = "Could not get location.");
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _retry() {
    setState(() {
      _phase = _VoicePhase.idle;
      _transcript = "";
      _errorMsg = null;
      _posting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: _phase == _VoicePhase.review ? 0.82 : 0.55,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (ctx, sc) => Container(
        decoration: BoxDecoration(
          color: context.bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: context.sheetShadow,
        ),
        child: ListView(
          controller: sc,
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 8,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          children: [
            const _SheetHandle(),
            const SizedBox(height: 16),
            Row(children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(
                  color: _phase == _VoicePhase.recording ? AppColors.error.withValues(alpha: 0.12) : context.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _phase == _VoicePhase.recording ? Icons.mic_rounded : Icons.mic_none_rounded,
                  color: _phase == _VoicePhase.recording ? AppColors.error : context.primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  _phase == _VoicePhase.review ? "Review your request" :
                  _phase == _VoicePhase.analyzing ? "Analyzing…" : "Voice Request",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary),
                ),
                Text(
                  _phase == _VoicePhase.review ? "Edit and post when ready" :
                  _phase == _VoicePhase.recording ? "Tap the button to stop" : "Tap the mic to start",
                  style: TextStyle(fontSize: 12, color: context.textTertiary),
                ),
              ]),
            ]),
            const SizedBox(height: 28),

            if (_phase == _VoicePhase.idle || _phase == _VoicePhase.recording) ...[
              Center(
                child: GestureDetector(
                  onTap: _phase == _VoicePhase.recording ? _stopAndAnalyze : _startRecording,
                  child: _phase == _VoicePhase.recording
                      ? AnimatedBuilder(
                          animation: _pulseAnim,
                          builder: (_, __) => Transform.scale(
                            scale: _pulseAnim.value,
                            child: const _MicButton(recording: true),
                          ),
                        )
                      : const _MicButton(recording: false),
                ),
              ),
              const SizedBox(height: 24),
              if (_transcript.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.primaryBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.mic_rounded, size: 13, color: context.primaryColor),
                        const SizedBox(width: 6),
                        Text("Live transcript", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.primaryColor)),
                      ]),
                      const SizedBox(height: 8),
                      Text(_transcript, style: TextStyle(fontSize: 13, color: context.textPrimary, height: 1.5)),
                    ],
                  ),
                ),
            ],

            if (_phase == _VoicePhase.analyzing) ...[
              const SizedBox(height: 16),
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 16),
              Center(
                child: Text("Analyzing your request…",
                    style: TextStyle(fontSize: 14, color: context.textSecondary)),
              ),
            ],

            if (_phase == _VoicePhase.review) ...[
              _CategoryOverrideSection(
                aiDetectedCategory: _aiDetectedCategory,
                selectedCategory: _category,
                onChanged: (v) => setState(() => _category = v),
              ),
              const SizedBox(height: 14),
              Text("Your transcript", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
              const SizedBox(height: 6),
              Container(
                width: double.infinity, padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.surf2Color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.borderColor),
                ),
                child: Text(_rawInput, style: TextStyle(fontSize: 13, color: context.textSecondary, height: 1.5)),
              ),
              const SizedBox(height: 14),
              _GpsLocationSection(
                lat: _lat, lng: _lng, gpsAddress: _gpsAddress,
                locating: _locating, disabled: _posting,
                onGetLocation: _getLocation,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _urduCtrl, minLines: 2, maxLines: 5,
                decoration: const InputDecoration(labelText: "Urdu summary (editable)", alignLabelWithHint: true),
              ),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: OutlinedButton.icon(
                  onPressed: _posting ? null : _retry,
                  icon: const Icon(Icons.replay_rounded, size: 16),
                  label: const Text("Re-record"),
                )),
                const SizedBox(width: 10),
                Expanded(child: FilledButton.icon(
                  onPressed: (_posting || _lat == null) ? null : _post,
                  icon: _posting
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 16),
                  label: const Text("Post request"),
                )),
              ]),
            ],

            if (_errorMsg != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: context.errorContainer, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(Icons.error_outline_rounded, size: 16, color: context.errorColor),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_errorMsg!, style: TextStyle(fontSize: 13, color: context.errorColor))),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({required this.recording});
  final bool recording;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 100, height: 100,
      decoration: BoxDecoration(
        color: recording ? AppColors.error : context.primaryColor,
        shape: BoxShape.circle,
        boxShadow: recording
            ? [BoxShadow(color: AppColors.error.withValues(alpha: 0.4), blurRadius: 24, spreadRadius: 4)]
            : context.buttonShadow,
      ),
      child: Icon(
        recording ? Icons.stop_rounded : Icons.mic_rounded,
        color: Colors.white,
        size: 44,
      ),
    );
  }
}

// ── Text Review Sheet ─────────────────────────────────────────────────────────

class _TextReviewSheet extends StatefulWidget {
  const _TextReviewSheet({
    required this.api,
    required this.token,
    required this.clientId,
    required this.rawInput,
    required this.aiData,
    this.initialLat,
    this.initialLng,
    this.initialGpsAddress,
  });
  final ApiClient api;
  final String token, clientId, rawInput;
  final Map<String, dynamic> aiData;
  final double? initialLat, initialLng;
  final String? initialGpsAddress;

  @override
  State<_TextReviewSheet> createState() => _TextReviewSheetState();
}

class _TextReviewSheetState extends State<_TextReviewSheet> {
  late final TextEditingController _urduCtrl;
  late String _category;
  late String _aiDetectedCategory;
  late String _audioBase64;
  double? _lat;
  double? _lng;
  String? _gpsAddress;
  bool _posting = false;
  bool _locating = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _lat = widget.initialLat;
    _lng = widget.initialLng;
    _gpsAddress = widget.initialGpsAddress;
    final rawCat = widget.aiData["category"]?.toString().trim() ?? "";
    _category = _kCategories.contains(rawCat) ? rawCat : _kCategories.first;
    _aiDetectedCategory = _category;
    _audioBase64 = widget.aiData["audioBase64"]?.toString() ?? "";
    _urduCtrl = TextEditingController(
      text: widget.aiData["urduSummary"]?.toString().trim().isNotEmpty == true
          ? widget.aiData["urduSummary"].toString() : widget.rawInput,
    );
  }

  @override
  void dispose() {
    _urduCtrl.dispose();
    super.dispose();
  }

  Future<void> _getLocation() async {
    setState(() { _locating = true; _errorMsg = null; });
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() => _errorMsg = "GPS is disabled. Please enable location services.");
        return;
      }
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) {
          if (mounted) setState(() => _errorMsg = "Location permission denied.");
          return;
        }
      }
      if (perm == LocationPermission.deniedForever) {
        if (mounted) setState(() => _errorMsg = "Permission permanently denied. Enable in app settings.");
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final address = await widget.api.reverseGeocode(pos.latitude, pos.longitude)
          ?? "${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}";
      if (mounted) setState(() { _lat = pos.latitude; _lng = pos.longitude; _gpsAddress = address; });
    } catch (_) {
      if (mounted) setState(() => _errorMsg = "Could not get location.");
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _post() async {
    if (_lat == null || _lng == null || _gpsAddress == null) return;
    setState(() { _posting = true; _errorMsg = null; });
    try {
      await widget.api.createRequestFromAiData(
        token: widget.token, clientId: widget.clientId,
        area: "$_gpsAddress||$_lat,$_lng",
        category: _category, urduSummary: _urduCtrl.text.trim(),
        audioBase64: _audioBase64, rawInput: widget.rawInput,
      );
      if (mounted) Navigator.pop(context, "posted");
    } catch (e) {
      if (mounted) setState(() {
        _posting = false;
        _errorMsg = e.toString().replaceFirst("Exception: ", "");
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.78, maxChildSize: 0.95, minChildSize: 0.5,
      builder: (ctx, sc) => Container(
        decoration: BoxDecoration(
          color: context.bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: context.sheetShadow,
        ),
        child: ListView(
          controller: sc,
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 8,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          children: [
            const _SheetHandle(),
            const SizedBox(height: 16),
            Row(children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(color: context.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.auto_fix_high_rounded, color: context.primaryColor, size: 20),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text("AI Analysis", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
                Text("Review and confirm before posting", style: TextStyle(fontSize: 12, color: context.textTertiary)),
              ]),
            ]),
            const SizedBox(height: 20),
            _CategoryOverrideSection(
              aiDetectedCategory: _aiDetectedCategory,
              selectedCategory: _category,
              onChanged: (v) => setState(() => _category = v),
            ),
            const SizedBox(height: 14),
            Text("Your description", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
            const SizedBox(height: 6),
            Container(
              width: double.infinity, padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.surf2Color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.borderColor),
              ),
              child: Text(widget.rawInput, style: TextStyle(fontSize: 13, color: context.textSecondary, height: 1.5)),
            ),
            const SizedBox(height: 14),
            _GpsLocationSection(
              lat: _lat, lng: _lng, gpsAddress: _gpsAddress,
              locating: _locating, disabled: _posting,
              onGetLocation: _getLocation,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _urduCtrl, minLines: 2, maxLines: 5,
              decoration: const InputDecoration(labelText: "Urdu summary (editable)", alignLabelWithHint: true),
            ),
            if (_errorMsg != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: context.errorContainer, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(Icons.error_outline_rounded, size: 16, color: context.errorColor),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_errorMsg!, style: TextStyle(fontSize: 13, color: context.errorColor))),
                ]),
              ),
            ],
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: _posting ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, size: 16),
                label: const Text("Cancel"),
              )),
              const SizedBox(width: 10),
              Expanded(child: FilledButton.icon(
                onPressed: (_posting || _lat == null) ? null : _post,
                icon: _posting
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded, size: 16),
                label: const Text("Post request"),
              )),
            ]),
          ],
        ),
      ),
    );
  }
}

// ── Review Dialog ─────────────────────────────────────────────────────────────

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
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Your rating", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textSecondary)),
          const SizedBox(height: 8),
          ValueListenableBuilder<int>(
            valueListenable: rating,
            builder: (_, value, __) => Column(children: [
              StarRatingInput(rating: value, onChanged: (v) => rating.value = v),
              const SizedBox(height: 6),
              Text("$value / 5 stars", style: TextStyle(fontSize: 13, color: context.textSecondary, fontWeight: FontWeight.w500)),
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

// ── Category Override Section ─────────────────────────────────────────────────

class _CategoryOverrideSection extends StatelessWidget {
  const _CategoryOverrideSection({
    required this.aiDetectedCategory,
    required this.selectedCategory,
    required this.onChanged,
  });
  final String aiDetectedCategory;
  final String selectedCategory;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final isOverridden = selectedCategory != aiDetectedCategory;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: context.primaryContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.primaryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.auto_awesome_rounded, size: 14, color: context.primaryColor),
            const SizedBox(width: 6),
            Text(
              "AI detected: $aiDetectedCategory",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.primaryColor),
            ),
            if (isOverridden) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: context.warningContainer,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text("Changed", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: context.warningColor)),
              ),
            ],
          ]),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _kCategories.contains(selectedCategory) ? selectedCategory : _kCategories.first,
            isDense: true,
            decoration: const InputDecoration(
              labelText: "Handyman category",
              prefixIcon: Icon(Icons.handyman_rounded, size: 18),
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            ),
            items: _kCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
            onChanged: (v) { if (v != null) onChanged(v); },
          ),
        ],
      ),
    );
  }
}

// ── GPS Location Section ──────────────────────────────────────────────────────

class _GpsLocationSection extends StatelessWidget {
  const _GpsLocationSection({
    required this.lat,
    required this.lng,
    required this.gpsAddress,
    required this.locating,
    required this.disabled,
    required this.onGetLocation,
  });
  final double? lat;
  final double? lng;
  final String? gpsAddress;
  final bool locating;
  final bool disabled;
  final VoidCallback onGetLocation;

  bool get _hasGps => lat != null && lng != null && gpsAddress != null;

  @override
  Widget build(BuildContext context) {
    if (_hasGps) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: context.primaryContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.primaryBorder),
        ),
        child: Row(
          children: [
            Icon(Icons.gps_fixed_rounded, size: 16, color: context.primaryColor),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("GPS location set", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.primaryColor)),
                  Text(
                    gpsAddress!,
                    style: TextStyle(fontSize: 12, color: context.textSecondary),
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: disabled ? null : onGetLocation,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text("Change", style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: context.errorContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(Icons.location_off_rounded, size: 15, color: context.errorColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "GPS location required to post a request",
                  style: TextStyle(fontSize: 13, color: context.errorColor, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: (locating || disabled) ? null : onGetLocation,
            icon: locating
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location_rounded, size: 16),
            label: Text(locating ? "Getting location…" : "Get GPS Location"),
            style: OutlinedButton.styleFrom(
              foregroundColor: context.primaryColor,
              side: BorderSide(color: context.primaryBorder),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Sheet Handle ──────────────────────────────────────────────────────────────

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
