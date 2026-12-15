import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:fldanplay/model/history.dart';
import 'package:fldanplay/model/video_info.dart';
import 'package:fldanplay/router.dart';
import 'package:path/path.dart' as path;

class ExternalOpenService {
  final AppLinks _appLinks = AppLinks();

  Future<void> initialize(List<String> arguments) async {
    if (Platform.isAndroid) {
      _appLinks.uriLinkStream.listen(_openUri);
      return;
    }

    if (Platform.isWindows || Platform.isLinux) {
      for (final argument in arguments) {
        final filePath = _localFilePath(argument);
        if (filePath == null) continue;
        final extension = path.extension(filePath).toLowerCase();
        if ((extension == '.mkv' || extension == '.mp4') &&
            await File(filePath).exists()) {
          _openFile(filePath);
          return;
        }
      }
    }
  }

  String? _localFilePath(String argument) {
    final uri = Uri.tryParse(argument);
    if (uri == null || uri.scheme != 'file') {
      return uri != null && uri.hasScheme && uri.hasAuthority ? null : argument;
    }
    try {
      return uri.toFilePath();
    } on UnsupportedError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  void _openUri(Uri uri) {
    if ((uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
      return;
    }
    final fileName = uri.pathSegments.isEmpty
        ? uri.toString()
        : uri.pathSegments.last;
    _openVideo(
      VideoInfo(
        currentVideoPath: uri.toString(),
        virtualVideoPath: uri.toString(),
        historiesType: HistoriesType.network,
        videoName: path.basenameWithoutExtension(fileName),
        name: fileName,
      ),
    );
  }

  void _openFile(String filePath) {
    final absolutePath = path.absolute(filePath);
    final fileName = path.basename(absolutePath);
    _openVideo(
      VideoInfo(
        currentVideoPath: absolutePath,
        virtualVideoPath: absolutePath,
        historiesType: HistoriesType.local,
        videoName: path.basenameWithoutExtension(fileName),
        name: fileName,
      ),
    );
  }

  void _openVideo(VideoInfo videoInfo) {
    router.go(rootPath);
    router.push(videoPlayerPath, extra: videoInfo);
  }
}
