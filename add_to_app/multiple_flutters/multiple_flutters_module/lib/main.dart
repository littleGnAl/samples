// Copyright 2021 The Flutter team. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart' as launcher;

import 'deferred_payload.dart' deferred as payload;

void main() => runApp(const MyApp(color: Colors.blue, label: 'Single'));

@pragma('vm:entry-point')
void topMain() => runApp(const MyApp(color: Colors.green, label: 'A / top'));

@pragma('vm:entry-point')
void bottomMain() =>
    runApp(const MyApp(color: Colors.purple, label: 'B / bottom'));

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.color, required this.label});

  final MaterialColor color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(
        colorSchemeSeed: color,
        appBarTheme: AppBarTheme(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 8,
        ),
      ),
      home: MyHomePage(title: label),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});
  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int? _counter = 0;
  late MethodChannel _channel;
  bool _loading = false;
  String _loadStatus = 'Not loaded';

  Future<void> _loadDeferred() async {
    setState(() {
      _loading = true;
      _loadStatus = 'Loading…';
    });
    final label = widget.title;
    var completed = false;
    debugPrint('[DeferredRepro] $label loadLibrary start');
    // Diagnose a stuck Future without replacing it with a timeout or retry.
    Future<void>.delayed(const Duration(seconds: 5), () {
      if (!completed && mounted) {
        debugPrint('[DeferredRepro] $label still pending after 5s');
        setState(() => _loadStatus = 'Still pending after 5s');
      }
    });
    try {
      await payload.loadLibrary();
      final result = payload.describe(label);
      debugPrint('[DeferredRepro] $label loadLibrary success: $result');
      if (mounted) setState(() => _loadStatus = result);
    } catch (error, stack) {
      debugPrint('[DeferredRepro] $label loadLibrary error: $error\n$stack');
      if (mounted) setState(() => _loadStatus = 'Error: $error');
    } finally {
      completed = true;
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _channel = const MethodChannel('multiple-flutters');
    _channel.setMethodCallHandler((call) async {
      if (call.method == "setCount") {
        // A notification that the host platform's data model has been updated.
        setState(() {
          _counter = call.arguments as int?;
        });
      } else {
        throw Exception('not implemented ${call.method}');
      }
    });
  }

  void _incrementCounter() {
    // Mutations to the data model are forwarded to the host platform.
    _channel.invokeMethod<void>("incrementCount", _counter);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!kIsWeb &&
                defaultTargetPlatform == TargetPlatform.android) ...[
              FilledButton(
                onPressed: !kDebugMode && !_loading ? _loadDeferred : null,
                child: const Text('Load deferred code'),
              ),
              Text(kDebugMode ? 'Use a release APK' : _loadStatus),
            ],
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            TextButton(
              onPressed: _incrementCounter,
              child: const Text('Add'),
            ),
            TextButton(
              onPressed: () {
                _channel.invokeMethod<void>("next", _counter);
              },
              child: const Text('Next'),
            ),
            ElevatedButton(
              onPressed: () async {
                // Use the url_launcher plugin to open the Flutter docs in
                // a browser.
                final url = Uri.parse('https://flutter.dev/docs');
                if (await launcher.canLaunchUrl(url)) {
                  await launcher.launchUrl(url);
                }
              },
              child: const Text('Open Flutter Docs'),
            ),
          ],
        ),
      ),
    );
  }
}
