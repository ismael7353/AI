import 'package:flowphone/auto_reply.dart';
import 'package:flowphone/premium_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FlowPhoneApp());
}

class FlowPhoneApp extends StatelessWidget {
  const FlowPhoneApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AutoReply AI',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6658F5)),
      useMaterial3: true,
    ),
    home: const AutoReplyShell(),
  );
}
