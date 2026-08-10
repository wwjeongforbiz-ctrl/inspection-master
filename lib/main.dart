import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'services/data_service.dart';
import 'theme/app_theme.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AppRoot());
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  late Future<void> _initFuture;
  final DataService _dataService = DataService();

  @override
  void initState() {
    super.initState();
    _initFuture = _dataService.init();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<DataService>.value(
      value: _dataService,
      child: MaterialApp(
        title: 'Inspection Master',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: FutureBuilder<void>(
          future: _initFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return const HomeScreen();
          },
        ),
      ),
    );
  }
}
