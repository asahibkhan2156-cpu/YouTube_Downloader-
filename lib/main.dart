import 'package:flutter/material.dart';
import 'package:flutter_yt_dlp/flutter_yt_dlp.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterYtDlpPlugin.initialize();
  MobileAds.instance.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blue),
      home: DownloadPage(),
    );
  }
}

class DownloadPage extends StatefulWidget {
  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  final TextEditingController _urlController = TextEditingController();
  String _progress = "Taiyar";
  DownloadTask? _currentTask;
  
  BannerAd? _bannerAd;
  bool _isBannerLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadBannerAd();
  }

  void _loadBannerAd() {
    _bannerAd = BannerAd(
      adUnitId: 'ca-app-pub-3940256099942544/6300978111', 
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          setState(() => _isBannerLoaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          debugPrint('Banner ad load nahi hua: $error');
        },
      ),
    )..load();
  }

  Future<bool> _requestPermission() async {
    final status = await Permission.storage.request();
    return status.isGranted;
  }

  Future<void> _startDownload() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      setState(() => _progress = "URL khali hai");
      return;
    }

    if (!await _requestPermission()) {
      setState(() => _progress = "Storage permission nahi mili");
      return;
    }

    try {
      setState(() => _progress = "Formats fetch ho rahe hain...");
      final formats = await FlutterYtDlpPlugin.getAllRawVideoWithSoundFormats(url);
      
      if (formats.isEmpty) {
        setState(() => _progress = "Koi format nahi mila");
        return;
      }

      final format = formats.first;
      final outputDir = (await getExternalStorageDirectory())!.path;

      setState(() => _progress = "Download shuru...");

      _currentTask = await FlutterYtDlpPlugin.download(
        format: format,
        outputDir: outputDir,
        url: url,
        originalName: "video_${DateTime.now().millisecondsSinceEpoch}",
        overwrite: true,
      );

      _currentTask!.progressStream.listen((progress) {
        setState(() {
          _progress = "Progress: ${(progress.percentage * 100).toStringAsFixed(1)}%";
        });
      });

      _currentTask!.stateStream.listen((state) {
        setState(() => _progress = "State: $state");
        if (state.toString().contains("completed")) {
          setState(() => _progress = "Download mukammal!");
        }
      });
    } catch (e) {
      setState(() => _progress = "Error: $e");
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    _currentTask?.cancel();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Video Downloader')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _urlController,
              decoration: const InputDecoration(
                labelText: 'Video URL dalein',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: _startDownload,
            child: const Text('Download'),
          ),
          const SizedBox(height: 20),
          Text(_progress, style: const TextStyle(fontSize: 16)),
          const Spacer(),
          if (_isBannerLoaded && _bannerAd != null)
            SizedBox(
              width: _bannerAd!.size.width.toDouble(),
              height: _bannerAd!.size.height.toDouble(),
              child: AdWidget(ad: _bannerAd!),
            ),
        ],
      ),
    );
  }
}
