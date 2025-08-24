// Copyright 2021 The Flutter team. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

// void main() => runApp(const MyApp(color: Colors.blue));

// @pragma('vm:entry-point')
// void topMain() => runApp(const MyApp(color: Colors.green));

// @pragma('vm:entry-point')
// void bottomMain() => runApp(const MyApp(color: Colors.purple));

// int _counter = 0;

class _CounterNotifier extends ChangeNotifier {
  int get counter => _counter;
  int _counter = 0;

  void increment() {
    ++_counter;
    notifyListeners();
  }
}

final _CounterNotifier _counterNotifier = _CounterNotifier();

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.color});

  final MaterialColor color;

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
      home: const MyHomePage(title: 'Flutter Demo Home Page'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});
  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> with WidgetsBindingObserver {
  late MethodChannel _channel;
  late final WebViewController webViewController;
  late int _counter;

  void _listener() {
    setState(() {
      _counter = _counterNotifier.counter;
    });
  }

  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    super.initState();

    _counterNotifier.addListener(_listener);
    _counter = _counterNotifier.counter;

    _channel = const MethodChannel('multiple-flutters');
    _channel.setMethodCallHandler((call) async {
      if (call.method == "setCount") {
        // A notification that the host platform's data model has been updated.
        // setState(() {
        //   _counter = call.arguments as int?;
        // });
      } else {
        throw Exception('not implemented ${call.method}');
      }
    });

    webViewController =
        WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onProgress: (int progress) {
                // Update loading bar.
              },
              onPageStarted: (String url) {},
              onPageFinished: (String url) {},
              onHttpError: (HttpResponseError error) {},
              onWebResourceError: (WebResourceError error) {},
              onNavigationRequest: (NavigationRequest request) {
                if (request.url.startsWith('https://www.youtube.com/')) {
                  return NavigationDecision.prevent;
                }
                return NavigationDecision.navigate;
              },
            ),
          )
          // ..loadRequest(Uri.parse('https://flutter.dev'));
          ..loadRequest(Uri.parse('https://www.baidu.com/'));
  }

  @override
  void dispose() {
    _counterNotifier.removeListener(_listener);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _incrementCounter() {
    // Mutations to the data model are forwarded to the host platform.
    // _channel.invokeMethod<void>("incrementCount", _counter);
    // setState(() {
    //   _counter++;
    // });
    _counterNotifier.increment();
  }

  @override
  Widget build(BuildContext context) {
    final viewId = View.of(context).viewId;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('viewId: $viewId'),
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            TextButton(onPressed: _incrementCounter, child: const Text('Add')),
            TextButton(
              onPressed: () {
                _channel.invokeMethod<void>("next", _counter);
              },
              child: const Text('Next'),
            ),
            TextField(),
            SizedBox(
              height: 200,
              child: WebViewWidget(controller: webViewController),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final viewId = View.of(context).viewId;
    print('AppLifecycleState: $state, viewId: $viewId');
  }
}

void main() {
  runWidget(
    MultiViewApp(
      viewBuilder: (context) {
        return MyApp(color: Colors.purple);
      },
    ),
  );
}

/// Calls [viewBuilder] for every view added to the app to obtain the widget to
/// render into that view. The current view can be looked up with [View.of].
class MultiViewApp extends StatefulWidget {
  const MultiViewApp({super.key, required this.viewBuilder});

  final WidgetBuilder viewBuilder;

  @override
  State<MultiViewApp> createState() => _MultiViewAppState();
}

class _MultiViewAppState extends State<MultiViewApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateViews();
  }

  @override
  void didUpdateWidget(MultiViewApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Need to re-evaluate the viewBuilder callback for all views.
    _views.clear();
    _updateViews();
  }

  @override
  void didChangeMetrics() {
    _updateViews();
  }

  Map<Object, Widget> _views = <Object, Widget>{};

  void _updateViews() {
    final Map<Object, Widget> newViews = <Object, Widget>{};
    for (final FlutterView view
        in WidgetsBinding.instance.platformDispatcher.views) {
      final Widget viewWidget = _views[view.viewId] ?? _createViewWidget(view);
      newViews[view.viewId] = viewWidget;
    }
    setState(() {
      _views = newViews;
    });
    if (!mapEquals(_views, newViews)) {
      setState(() {
        _views = newViews;
      });
    }
  }

  Widget _createViewWidget(FlutterView view) {
    return View(view: view, child: Builder(builder: widget.viewBuilder));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Inherited widget here
    return ViewCollection(views: _views.values.toList(growable: false));
  }
}
