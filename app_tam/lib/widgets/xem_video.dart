import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../theme.dart';

/// Phát video kết quả (có tô mask, số ID) ngay trong app.
///
/// Máy chủ đã chuyển video sang chuẩn H.264 nên điện thoại phát được.
class XemVideo extends StatefulWidget {
  final String url;
  const XemVideo({super.key, required this.url});

  @override
  State<XemVideo> createState() => _XemVideoState();
}

class _XemVideoState extends State<XemVideo> {
  late final VideoPlayerController _c;
  bool _loi = false;
  bool _sanSang = false;

  @override
  void initState() {
    super.initState();
    _c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _moVideo();
  }

  Future<void> _moVideo() async {
    try {
      await _c.initialize();
      await _c.setLooping(true);
      _sanSang = true;
    } catch (_) {
      _loi = true;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _batTat() {
    setState(() {
      if (_c.value.isPlaying) {
        _c.pause();
      } else {
        _c.play();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loi) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Mau.nenPhu, borderRadius: BorderRadius.circular(Bo.vua)),
        child: const Text(
          'Không mở được video. Kiểm tra kết nối với máy chủ rồi thử lại.',
          style: Chu.phu,
        ),
      );
    }
    if (!_sanSang) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: Colors.black, borderRadius: BorderRadius.circular(Bo.vua)),
        child: const CircularProgressIndicator(color: Colors.white),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(Bo.vua),
      child: Container(
        color: Colors.black,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: _c.value.aspectRatio,
              child: GestureDetector(
                onTap: _batTat,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(_c),
                    if (!_c.value.isPlaying)
                      Container(
                        decoration: const BoxDecoration(
                            color: Colors.black45, shape: BoxShape.circle),
                        padding: const EdgeInsets.all(12),
                        child: const Icon(Icons.play_arrow_rounded,
                            color: Colors.white, size: 46),
                      ),
                  ],
                ),
              ),
            ),
            VideoProgressIndicator(
              _c,
              allowScrubbing: true,
              padding: const EdgeInsets.symmetric(vertical: 6),
              colors: const VideoProgressColors(
                playedColor: Mau.laNon,
                bufferedColor: Colors.white24,
                backgroundColor: Colors.white12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
