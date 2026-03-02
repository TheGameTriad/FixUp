import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/models.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = ApiClient();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _phone = TextEditingController();
  final _addressOrArea = TextEditingController();
  final _profession = TextEditingController();
  bool _saving = false;
  List<Review> _reviews = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = context.read<AuthController>().session!;
    try {
      final profile = await _api.userDetails(session);
      _firstName.text = profile["firstName"]?.toString() ?? "";
      _lastName.text = profile["lastName"]?.toString() ?? "";
      _phone.text = profile["phoneNumber"]?.toString() ?? "";
      if (session.role == UserRole.client) {
        _addressOrArea.text = profile["address"]?.toString() ?? "";
      } else {
        _addressOrArea.text = profile["area"]?.toString() ?? "";
        _profession.text = profile["profession"]?.toString() ?? "";
      }
      final reviews = await _api.reviews(
        token: session.token,
        handyman: session.role == UserRole.handyman,
        userId: session.id,
      );
      if (mounted) setState(() => _reviews = reviews);
    } catch (_) {}
  }

  Future<void> _save() async {
    final session = context.read<AuthController>().session!;
    setState(() => _saving = true);
    try {
      final payload = <String, dynamic>{
        "firstName": _firstName.text.trim(),
        "lastName": _lastName.text.trim(),
        "phoneNumber": _phone.text.trim(),
      };
      if (session.role == UserRole.client) {
        payload["address"] = _addressOrArea.text.trim();
      } else {
        payload["area"] = _addressOrArea.text.trim();
        payload["profession"] = _profession.text.trim();
      }
      await _api.updateProfile(session, payload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Profile updated")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteMyProfile() async {
    final auth = context.read<AuthController>();
    final session = auth.session!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete profile?"),
        content: const Text("This action is permanent and will remove your account."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _saving = true);
    try {
      await _api.deleteOwnProfile(session);
      if (!mounted) return;
      auth.logout();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Profile deleted successfully.")),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.read<AuthController>().session!;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEFF6FF), Color(0xFFFFFFFF)],
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  TextField(controller: _firstName, decoration: const InputDecoration(labelText: "First name")),
                  const SizedBox(height: 8),
                  TextField(controller: _lastName, decoration: const InputDecoration(labelText: "Last name")),
                  const SizedBox(height: 8),
                  TextField(controller: _phone, decoration: const InputDecoration(labelText: "Phone")),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _addressOrArea,
                    decoration: InputDecoration(labelText: session.role == UserRole.client ? "Address" : "Area"),
                  ),
                  if (session.role == UserRole.handyman) ...[
                    const SizedBox(height: 8),
                    TextField(controller: _profession, decoration: const InputDecoration(labelText: "Profession")),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _saving ? null : _save, child: const Text("Save profile")),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                    ),
                    onPressed: _saving ? null : _deleteMyProfile,
                    icon: const Icon(Icons.delete_forever),
                    label: const Text("Delete my profile"),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text("Reviews", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (_reviews.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFDCE7FF)),
              ),
              child: Text(
                "No reviews yet.",
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF334155)),
              ),
            ),
          for (final review in _reviews)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFFFFF), Color(0xFFF8FBFF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFDEE9FF)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF4CC),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              "${review.rating.toStringAsFixed(1)}/5",
                              style: const TextStyle(
                                color: Color(0xFF92400E),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ...List.generate(5, (index) {
                            final filled = index < review.rating.round().clamp(0, 5);
                            return Padding(
                              padding: const EdgeInsets.only(right: 2),
                              child: Icon(
                                filled ? Icons.star_rounded : Icons.star_outline_rounded,
                                size: 18,
                                color: filled ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8),
                              ),
                            );
                          }),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        review.comment.isEmpty ? "No written comment provided." : review.comment,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: const Color(0xFF1E293B),
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

