import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';

import 'src/app.dart';
import 'src/core/auth_controller.dart';
import 'src/core/socket_controller.dart';
import 'src/core/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  runApp(const FixUpBootstrap());
}

class FixUpBootstrap extends StatelessWidget {
  const FixUpBootstrap({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthController()),
        ChangeNotifierProvider(create: (_) => ThemeController()),
        Provider(create: (_) => SocketController()),
      ],
      child: const FixUpApp(),
    );
  }
}
