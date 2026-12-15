import 'package:video_player/video_player.dart';

/// A browser has no file paths: a picked clip is a data URL, a link is a URL.
VideoPlayerController demoVideoController(String src) =>
    VideoPlayerController.networkUrl(Uri.parse(src));
