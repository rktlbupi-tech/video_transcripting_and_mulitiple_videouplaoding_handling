import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Video Upload Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.grey[50],
        fontFamily: 'Poppins',
      ),
      home: VideoUploadPage(),
    );
  }
}

class VideoUploadPage extends StatefulWidget {
  @override
  _VideoUploadPageState createState() => _VideoUploadPageState();
}

class _VideoUploadPageState extends State<VideoUploadPage> {
  List<File> selectedVideos = [];
  Map<String, double> uploadProgress = {};
  Map<String, int> uploadedMB = {};
  Map<String, int> totalMB = {};
  Map<String, String> uploadSpeed = {};
  List<String> uploadHistory = [];
  bool isPicking = false;

  Future<void> pickVideos() async {
    if (isPicking) return;
    setState(() => isPicking = true);

    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.video,
      );

      if (result != null) {
        List<File> videos = result.paths.map((path) => File(path!)).toList();
        setState(() => selectedVideos.addAll(videos));

        for (var video in videos) {
          uploadVideo(video);
        }
      }
    } catch (e) {
      print('Error picking videos: $e');
    } finally {
      setState(() => isPicking = false);
    }
  }

  Future<void> uploadVideo(File video) async {
    final chunkSize = 5 * 1024 * 1024;
    final fileName = video.path.split('/').last;
    final appDir = await getApplicationDocumentsDirectory();
    final uploadFile = File('${appDir.path}/$fileName');
    final totalSize = await video.length();

    setState(() {
      uploadProgress[fileName] = 0;
      uploadedMB[fileName] = 0;
      totalMB[fileName] = (totalSize / (1024 * 1024)).ceil();
      uploadSpeed[fileName] = '0 KB/s';
    });

    final input = video.openRead();
    final sink = uploadFile.openWrite();
    int uploadedBytes = 0;
    int lastUploaded = 0;
    final stopwatch = Stopwatch()..start();

    await for (var chunk in input) {
      for (int start = 0; start < chunk.length; start += chunkSize) {
        int end = (start + chunkSize > chunk.length)
            ? chunk.length
            : start + chunkSize;
        Uint8List subChunk = Uint8List.fromList(chunk.sublist(start, end));
        sink.add(subChunk);
        uploadedBytes += subChunk.length;

        final elapsedSeconds = stopwatch.elapsedMilliseconds / 1000;
        if (elapsedSeconds > 0) {
          int bytesUploadedSinceLast = uploadedBytes - lastUploaded;
          double speed = bytesUploadedSinceLast / elapsedSeconds;
          String speedText = speed > 1024 * 1024
              ? '${(speed / (1024 * 1024)).toStringAsFixed(2)} MB/s'
              : '${(speed / 1024).toStringAsFixed(1)} KB/s';

          setState(() {
            uploadProgress[fileName] = uploadedBytes / totalSize;
            uploadedMB[fileName] = (uploadedBytes / (1024 * 1024)).ceil();
            uploadSpeed[fileName] = speedText;
          });

          lastUploaded = uploadedBytes;
          stopwatch.reset();
        }

        await Future.delayed(Duration(milliseconds: 50));
      }
    }

    await sink.close();

    setState(() {
      uploadProgress[fileName] = 1.0;
      uploadedMB[fileName] = totalMB[fileName] ?? 0;
      uploadSpeed[fileName] = 'Completed';
      uploadHistory.add(fileName);
    });
  }

  Widget buildVideoTile(File video) {
    final fileName = video.path.split('/').last;
    final progress = uploadProgress[fileName] ?? 0.0;
    final uploaded = uploadedMB[fileName] ?? 0;
    final total = totalMB[fileName] ?? 0;
    final speed = uploadSpeed[fileName] ?? '0 KB/s';

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.purpleAccent, Colors.deepPurpleAccent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.purple.shade200,
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fileName,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white.withOpacity(0.3),
              valueColor: AlwaysStoppedAnimation<Color>(Colors.yellowAccent),
            ),
          ),
          SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$uploaded MB / $total MB',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
              Text(
                speed,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          SizedBox(height: 4),
          Text(
            '${(progress * 100).toStringAsFixed(0)}%',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildHistory() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Upload History',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.deepPurple,
            ),
          ),
          SizedBox(height: 8),
          if (uploadHistory.isEmpty)
            Text(
              'No uploads yet.',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ...uploadHistory.map(
            (fileName) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.check_circle, color: Colors.green),
              title: Text(fileName),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Video Upload Demo'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
      ),
      body: Column(
        children: [
          SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ElevatedButton.icon(
              onPressed: isPicking ? null : pickVideos,
              icon: Icon(Icons.video_library, color: Colors.white),
              label: Text(
                isPicking ? 'Picking...' : 'Pick Videos',
                style: TextStyle(color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                backgroundColor: Colors.deepPurple,
                elevation: 6,
              ),
            ),
          ),
          SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: [
                ...selectedVideos.map(buildVideoTile).toList(),
                SizedBox(height: 20),
                buildHistory(),
                SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
