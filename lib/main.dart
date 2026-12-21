import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EvaluasiUinApp());
}

class EvaluasiUinApp extends StatelessWidget {
  const EvaluasiUinApp({super.key});

  @override
  Widget build(BuildContext context) {
    const sageGreen = Color(0xFF789A7A);
    const softCreamWhite = Color(0xFFF7FAF7);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Evaluasi Nilai MK',
      theme: ThemeData(
        scaffoldBackgroundColor: softCreamWhite,
        colorScheme: ColorScheme.fromSeed(
          seedColor: sageGreen,
          primary: sageGreen,
          surface: softCreamWhite,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: sageGreen,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        useMaterial3: true,
      ),
      home: const EvaluasiWebViewPage(),
    );
  }
}

class EvaluasiWebViewPage extends StatefulWidget {
  const EvaluasiWebViewPage({super.key});

  @override
  State<EvaluasiWebViewPage> createState() => _EvaluasiWebViewPageState();
}

class _EvaluasiWebViewPageState extends State<EvaluasiWebViewPage> {
  static const String _targetUrl = 'https://evaluasinilaimk.infinityfree.io';

  late final WebViewController _controller;
  int _progress = 0;
  String? _errorDescription;

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFF7FAF7))
      ..addJavaScriptChannel(
        'PrintChannel',
        onMessageReceived: (JavaScriptMessage message) async {
          if (message.message == 'print') {
            final currentUrl = await _controller.currentUrl() ?? _targetUrl;
            final uri = Uri.parse(currentUrl);
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            if (!mounted) return;
            setState(() {
              _progress = progress;
              if (progress == 100) {
                _errorDescription = null;
              }
            });
          },
          onPageStarted: (String url) {
            if (!mounted) return;
            setState(() {
              _errorDescription = null;
            });
          },
          onPageFinished: (String url) async {
            await _controller.runJavaScript('''
              window.print = function() {
                if (window.PrintChannel) {
                  window.PrintChannel.postMessage('print');
                }
              };
            ''');
          },
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame ?? true) {
              if (!mounted) return;
              setState(() {
                _errorDescription = error.description;
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(_targetUrl));

    if (_controller.platform is AndroidWebViewController) {
      final androidController =
          _controller.platform as AndroidWebViewController;
      AndroidWebViewController.enableDebugging(false);
      androidController.setMediaPlaybackRequiresUserGesture(false);
      androidController.setOnShowFileSelector(_androidFilePicker);
    }
  }

  Future<List<String>> _androidFilePicker(FileSelectorParams params) async {
    final isImageOnly = params.acceptTypes.any((t) => t.startsWith('image/'));
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: params.mode == FileSelectorMode.openMultiple,
      type: isImageOnly ? FileType.image : FileType.any,
    );

    if (result == null) return [];

    return result.paths
        .whereType<String>()
        .map((path) => Uri.file(path).toString())
        .toList();
  }

  Future<void> _reloadPage() async {
    setState(() {
      _errorDescription = null;
      _progress = 0;
    });
    await _controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Evaluasi Nilai MK'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Muat ulang',
              onPressed: _reloadPage,
            ),
          ],
          bottom: _progress > 0 && _progress < 100
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(3),
                  child: LinearProgressIndicator(
                    value: _progress / 100,
                    color: Colors.white,
                    backgroundColor: Colors.white24,
                  ),
                )
              : null,
        ),
        body: _errorDescription != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.wifi_off,
                        size: 48,
                        color: Color(0xFF789A7A),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Halaman gagal dimuat',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _errorDescription!,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF789A7A),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _reloadPage,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              )
            : WebViewWidget(controller: _controller),
      ),
    );
  }
}
