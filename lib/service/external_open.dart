import 'dart:async';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:fldanplay/model/history.dart';
import 'package:fldanplay/model/video_info.dart';
import 'package:fldanplay/router.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as path;

class ExternalOpenService {
  final AppLinks _appLinks = AppLinks();

  StreamSubscription<dynamic>? _subscription;
  int _request = 0;
  bool _disposed = false;

  void initialize(List<String> arguments) {
    if (Platform.isAndroid) {
      _subscription = _appLinks.uriLinkStream.listen(_openUri);
    } else if (Platform.isWindows || Platform.isLinux) {
      _subscription = _desktopRequests(arguments)
          .asyncMap(_openFiles)
          .listen(null);
    }
  }

  Stream<List<String>> _desktopRequests(List<String> arguments) async* {
    // Windows app_links also queues the launch argument when it has a
    // scheme (including drive letters). Linux registers after first launch.
    final queued =
        (Platform.isWindows || Platform.isLinux) &&
        arguments.length == 1 &&
        Uri.tryParse(arguments.single)?.scheme == 'file';
    if (!queued && arguments.isNotEmpty) yield arguments;
    yield* _appLinks.stringLinkStream.map((link) => [link]);
  }

  void dispose() {
    _disposed = true;
    _subscription?.cancel();
  }

  Future<void> _openFiles(List<String> arguments) async {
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

  String? _localFilePath(String argument) {
    if (Platform.isWindows && path.isAbsolute(argument)) return argument;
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

  Future<void> _openVideo(VideoInfo videoInfo) async {
    if (_disposed) return;
    final request = ++_request;
    router.go(rootPath);
    // Let the old PlayerPageHost unmount and restore system UI before
    // creating the next session. Only the latest pending request may push.
    await WidgetsBinding.instance.endOfFrame;
    if (_disposed || request != _request) return;
    router.push(videoPlayerPath, extra: videoInfo);
  }
}
