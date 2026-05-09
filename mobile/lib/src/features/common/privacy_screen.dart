import 'package:flutter/material.dart';

import '../../core/theme.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = [
    (
      icon: Icons.visibility_outlined,
      title: 'Information We Collect',
      body:
          'We collect information you provide when registering — name, email, phone number and service area — as well as usage data to improve the platform.',
    ),
    (
      icon: Icons.storage_outlined,
      title: 'How We Use Your Data',
      body:
          'Your data is used to match clients with handymen, process job requests and improve our AI matching pipeline. We do not sell personal information to third parties.',
    ),
    (
      icon: Icons.lock_outline_rounded,
      title: 'Data Security',
      body:
          'All data is transmitted over TLS/HTTPS. Passwords are hashed and never stored in plain text. Access to production systems is strictly controlled.',
    ),
    (
      icon: Icons.phone_android_outlined,
      title: 'Device Permissions',
      body:
          'FixUp may request microphone access for voice job posting and location access for precise job delivery. You can revoke these from device settings at any time.',
    ),
    (
      icon: Icons.notifications_outlined,
      title: 'Communications',
      body:
          'By signing up you consent to transactional messages (job updates, offer alerts). Non-essential communications can be disabled in profile settings.',
    ),
    (
      icon: Icons.delete_outline_rounded,
      title: 'Account Deletion',
      body:
          'You may permanently delete your account and all associated data from the Profile screen. Deletion is processed within 30 days.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              size: 18, color: context.textSecondary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Privacy Policy',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: context.textPrimary),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.primaryContainer,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.primaryBorder, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.shield_outlined,
                      size: 18, color: context.primaryColor),
                  const SizedBox(width: 8),
                  Text(
                    'Last updated: April 2025',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: context.primaryColor, fontWeight: FontWeight.w700),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  'FixUp is committed to protecting your privacy. This policy explains how we collect, use and safeguard your personal information.',
                  style: TextStyle(
                      fontSize: 13,
                      color: context.textSecondary,
                      height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          ..._sections.map((s) => _SectionCard(
                icon: s.icon,
                title: s.title,
                body: s.body,
              )),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.surfColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.borderColor, width: 0.8),
        boxShadow: context.cardShadow,
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: context.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: context.primaryColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondary,
                      height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
