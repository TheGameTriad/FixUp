import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth_controller.dart';
import '../../core/models.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  static const routeName = "/signup";

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static const List<String> _cities = [
    "Islamabad",
    "Rawalpindi",
    "Lahore",
    "Karachi",
    "Peshawar",
    "Faisalabad",
  ];
  static const List<String> _professions = [
    "Electrician",
    "Plumber",
    "Carpenter",
    "Painter",
    "AC Technician",
    "General Handyman",
  ];

  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _address = TextEditingController();

  UserRole _role = UserRole.client;
  String _selectedCity = _cities.first;
  String _selectedProfession = _professions.first;
  bool _appear = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 80), () {
      if (mounted) setState(() => _appear = true);
    });
  }

  Future<void> _signup() async {
    final auth = context.read<AuthController>();
    try {
      if (_role == UserRole.client) {
        await auth.signupClient({
          "firstName": _firstName.text.trim(),
          "lastName": _lastName.text.trim(),
          "email": _email.text.trim(),
          "phoneNumber": _phone.text.trim(),
          "address": _address.text.trim(),
          "password": _password.text.trim(),
        });
      } else {
        await auth.signupHandyman({
          "firstName": _firstName.text.trim(),
          "lastName": _lastName.text.trim(),
          "email": _email.text.trim(),
          "phoneNumber": _phone.text.trim(),
          "area": _selectedCity,
          "profession": _selectedProfession,
          "password": _password.text.trim(),
        });
      }
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Account created")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<AuthController>().isBusy;
    return Scaffold(
      appBar: AppBar(title: const Text("Create account")),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFF8FAFC), Color(0xFFFFFBEB)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AnimatedSlide(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              offset: _appear ? Offset.zero : const Offset(0, 0.08),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 360),
                opacity: _appear ? 1 : 0,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                  children: [
                    SegmentedButton<UserRole>(
                      segments: const [
                        ButtonSegment(value: UserRole.client, label: Text("Client")),
                        ButtonSegment(value: UserRole.handyman, label: Text("Handyman")),
                      ],
                      selected: {_role},
                      onSelectionChanged: (s) => setState(() => _role = s.first),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _firstName,
                      decoration: const InputDecoration(labelText: "First Name", prefixIcon: Icon(Icons.badge_outlined)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _lastName,
                      decoration: const InputDecoration(labelText: "Last Name", prefixIcon: Icon(Icons.badge_outlined)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _email,
                      decoration: const InputDecoration(labelText: "Email", prefixIcon: Icon(Icons.email_outlined)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _phone,
                      decoration: const InputDecoration(labelText: "Phone", prefixIcon: Icon(Icons.call_outlined)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: "Password", prefixIcon: Icon(Icons.lock_outline_rounded)),
                    ),
                    const SizedBox(height: 8),
                    if (_role == UserRole.client)
                      TextField(
                        controller: _address,
                        decoration: const InputDecoration(labelText: "Address", prefixIcon: Icon(Icons.location_on_outlined)),
                      ),
                    if (_role == UserRole.handyman) ...[
                      DropdownButtonFormField<String>(
                        initialValue: _selectedCity,
                        decoration: const InputDecoration(
                          labelText: "City",
                          prefixIcon: Icon(Icons.location_city_outlined),
                        ),
                        items: _cities
                            .map((city) => DropdownMenuItem<String>(value: city, child: Text(city)))
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _selectedCity = value);
                        },
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedProfession,
                        decoration: const InputDecoration(
                          labelText: "Profession",
                          prefixIcon: Icon(Icons.construction_outlined),
                        ),
                        items: _professions
                            .map((profession) => DropdownMenuItem<String>(value: profession, child: Text(profession)))
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _selectedProfession = value);
                        },
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(onPressed: busy ? null : _signup, child: const Text("Create account")),
                  ],
                ),
              ),
            ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

