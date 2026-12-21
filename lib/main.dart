import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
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
    return MaterialApp(
      title: 'Evaluasi Nilai MK',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF657F58),
        useMaterial3: true,
      ),
      home: const WebViewHomePage(),
    );
  }
}

class WebViewHomePage extends StatefulWidget {
  const WebViewHomePage({super.key});

  @override
  State<WebViewHomePage> createState() => _WebViewHomePageState();
}

class _WebViewHomePageState extends State<WebViewHomePage> {
  static const String _baseUrl = 'https://evaluasinilaimk.infinityfree.io/';
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onNavigationRequest: (NavigationRequest request) {
            return NavigationDecision.navigate;
          },
        ),
      )
      ..addJavaScriptChannel(
        'ExportChannel',
        onMessageReceived: _handleExportMessage,
      )
      ..addJavaScriptChannel(
        'PrintChannel',
        onMessageReceived: _handlePrintMessage,
      )
      ..loadRequest(Uri.parse('${_baseUrl}index.php'));

    if (_controller.platform is AndroidWebViewController) {
      final androidController = _controller.platform as AndroidWebViewController;
      androidController.setMediaPlaybackRequiresUserGesture(false);
      androidController.setOnShowFileSelector((FileSelectorParams params) async {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
          allowMultiple: params.mode == FileSelectorMode.openMultiple,
        );
        if (result == null || result.files.isEmpty) return <String>[];
        return result.files
            .where((f) => f.path != null)
            .map((f) => Uri.file(f.path!).toString())
            .toList();
      });
    }
  }

  Future<void> _handleExportMessage(JavaScriptMessage msg) async {
    try {
      final decoded = jsonDecode(msg.message);
      if (decoded is! Map<String, dynamic>) return;
      if (decoded['type'] != 'save_png') return;

      final base64Str = (decoded['base64'] ?? '') as String;
      if (base64Str.isEmpty) return;

      final filename =
          (decoded['filename'] ?? 'e-kartu-uin-salatiga.png') as String;
      final bytes = base64Decode(base64Str);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$filename');
      await file.writeAsBytes(bytes, flush: true);

      if (!mounted) return;
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'E-Kartu UIN Salatiga',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan PNG: $e')),
      );
    }
  }

  Future<void> _handlePrintMessage(JavaScriptMessage msg) async {
    try {
      String targetUrl =
          '${_baseUrl}api/profil.php?action=print_card&t=${DateTime.now().millisecondsSinceEpoch}';
      final raw = msg.message.trim();

      if (raw.startsWith('{')) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic> && decoded['url'] is String) {
          final rel = (decoded['url'] as String).trim();
          targetUrl = rel.startsWith('http') ? rel : '$_baseUrl$rel';
        }
      } else if (raw.startsWith('http')) {
        targetUrl = raw;
      } else if (raw.startsWith('api/')) {
        targetUrl = '$_baseUrl$raw';
      }

      await _controller.loadRequest(Uri.parse(targetUrl));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuka halaman cetak: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else if (mounted) {
          Navigator.of(context).maybePop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Evaluasi Nilai MK'),
          backgroundColor: const Color(0xFF657F58),
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => _controller.reload(),
            ),
          ],
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_isLoading)
              const LinearProgressIndicator(minHeight: 3),
          ],
        ),
      ),
    );
  }
}
