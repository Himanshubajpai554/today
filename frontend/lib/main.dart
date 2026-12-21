import 'package:flutter/material.dart';
import 'screens/admin_screen.dart';
import 'screens/login_screen.dart';
import 'screens/staff_screen.dart';
import 'state/app_state.dart';

void main() {
  runApp(TaskManagerApp());
}

class TaskManagerApp extends StatelessWidget {
  final AppState appState;

  TaskManagerApp({super.key, AppState? appState})
    : appState = appState ?? AppState.create();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task Manager (Rust + Flutter)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          if (!appState.isAuthenticated) {
            return LoginScreen(appState: appState);
          }
          if (appState.currentUser?.isAdmin == true) {
            return AdminScreen(appState: appState);
          }
          return StaffScreen(appState: appState);
        },
      ),
    );
  }
}
