import 'dart:async';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:fldanplay/model/video_info.dart';
import 'package:fldanplay/router.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as path;

class ExternalOpenService {
  static const _argumentPrefix = 'fldanplay-arg:';
  StreamSubscription<String>? _subscription;
  int _request = 0;
  bool _disposed = false;

  void initialize(List<String> arguments) {
    if (Platform.isAndroid) {
      _subscription = AppLinks().stringLinkStream.listen(_open);
    } else if (Platform.isWindows || Platform.isLinux) {
      _subscription = AppLinks().stringLinkStream
          .where((link) => link.startsWith(_argumentPrefix))
          .listen((a) => _open(a.substring(_argumentPrefix.length)));
      if (arguments.isNotEmpty) {
        final argument = arguments.first;
        if (argument.startsWith(_argumentPrefix)) {
          _open(argument.substring(_argumentPrefix.length));
        } else {
          _open(argument);
        }
      }
    }
  }

  void dispose() {
    _disposed = true;
    _subscription?.cancel();
  }

  Future<void> _open(String address) async {
    if (_disposed || address.isEmpty) return;
    final uri = Uri.tryParse(address);
    final network = uri?.scheme == 'http' || uri?.scheme == 'https';
    final segments = network ? uri!.pathSegments : null;
    final fileName = segments == null
        ? path.basename(address)
        : segments.isEmpty || segments.last.isEmpty
        ? address
        : segments.last;
    final videoInfo = VideoInfo(
      currentVideoPath: address,
      virtualVideoPath: address,
      historiesType: network ? .network : .local,
      videoName: path.basenameWithoutExtension(fileName),
      name: fileName,
    );
    final request = ++_request;
    router.go(rootPath);
    await WidgetsBinding.instance.endOfFrame;
    if (_disposed || request != _request) return;
    router.push(videoPlayerPath, extra: videoInfo);
  }
}
