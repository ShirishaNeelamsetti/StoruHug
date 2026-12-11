import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/songlist_provider.dart';
import 'features/songlist.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => SonglistProvider()..getSongs(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Bedtime Stories',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const SongsListPage(),
    );
  }
}
