import 'package:flutter/material.dart';

import '../core/models.dart';

class ActiveJobBanner extends StatelessWidget {
  const ActiveJobBanner({
    super.key,
    required this.job,
    required this.onOpen,
    required this.title,
  });

  final JobRequest job;
  final VoidCallback onOpen;
  final String title;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFEAF1FF), Color(0xFFFFF8D6)]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD7E5FF)),
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 6))],
      ),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFF1D4ED8),
          child: Icon(Icons.bolt, color: Colors.white),
        ),
        title: Text(title, style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w700)),
        subtitle: Text(
          job.job.isEmpty ? (job.aiSummary ?? "In progress") : job.job,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Color(0xFF334155)),
        ),
        trailing: FilledButton.tonal(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1D4ED8), foregroundColor: Colors.white),
          onPressed: onOpen,
          child: const Text("Open"),
        ),
      ),
    );
  }
}

