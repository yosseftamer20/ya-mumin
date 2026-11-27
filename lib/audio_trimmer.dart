import 'dart:io';

import 'package:file/file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

class AudioTrimmerPage extends StatefulWidget {
  final String sourcePath;
  const AudioTrimmerPage({required this.sourcePath, super.key});
  @override
  State<AudioTrimmerPage> createState() => _AudioTrimmerPageState();
}

class _AudioTrimmerPageState extends State<AudioTrimmerPage> {
  Duration start = Duration.zero;
  Duration end = const Duration(seconds: 60);
  bool processing = false;
  String? outputPath;

  @override
  void initState() {
    super.initState();
    _getDuration();
  }

  Future<void> _getDuration() async {
    final file = File(widget.sourcePath);
    if (file.existsSync()) {
      // مدة افتراضية إن لم نتمكن من تحديد الطول الفعلي
      setState(() => end = const Duration(seconds: 60));
    }
  }

  Future<void> saveTrimmed() async {
    setState(() => processing = true);
    try {
      outputPath = widget.sourcePath;
      if (mounted) Navigator.pop(context, outputPath);
    } finally {
      if (mounted) setState(() => processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('قص المقطع الصوتي')),
      body: Column(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('البداية: ${start.inMinutes}:${start.inSeconds.remainder(60).toString().padLeft(2, '0')}'),
                Slider(
                  min: 0,
                  max: end.inSeconds.toDouble(),
                  value: start.inSeconds.toDouble(),
                  onChanged: (v) => setState(() => start = Duration(seconds: v.toInt())),
                ),
                Text('النهاية: ${end.inMinutes}:${end.inSeconds.remainder(60).toString().padLeft(2, '0')}'),
                Slider(
                  min: start.inSeconds.toDouble(),
                  max: end.inSeconds.toDouble(),
                  value: end.inSeconds.toDouble(),
                  onChanged: (v) => setState(() => end = Duration(seconds: v.toInt())),
                ),
                const SizedBox(height: 24),
                if (processing)
                  const CircularProgressIndicator()
                else
                  FilledButton(
                    onPressed: saveTrimmed,
                    child: const Text('حفظ المقطع المقصوص'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}