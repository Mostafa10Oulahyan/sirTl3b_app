import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/env/env.dart';
import 'state/app_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Env.load();
  runApp(const PlaygroundRoot());
}

class PlaygroundRoot extends StatelessWidget {
  const PlaygroundRoot({super.key, this.store});

  final AppStore? store;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppStore>(
      create: (_) => store ?? AppStore(),
      child: const PlaygroundApp(),
    );
  }
}
