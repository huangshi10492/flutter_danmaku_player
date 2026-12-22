import 'package:fldanplay/model/stream_media.dart';
import 'package:fldanplay/model/video_info.dart';
import 'package:fldanplay/service/configure.dart';
import 'package:fldanplay/service/global.dart';
import 'package:fldanplay/service/player/player.dart';
import 'package:fldanplay/service/player/track_manager.dart';
import 'package:fldanplay/service/stream_media_explorer.dart';
import 'package:fldanplay/utils/video_player_utils.dart';
import 'package:fldanplay/widget/settings/settings_section.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forui/forui.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:signals_flutter/signals_flutter.dart';

class AudioTrackPage extends StatelessWidget {
  const AudioTrackPage({
    super.key,
    required this.playerService,
    required this.onStreamReload,
  });

  final VideoPlayerService playerService;
  final VoidCallback onStreamReload;

  @override
  Widget build(BuildContext context) {
    final explorer = GetIt.I.get<StreamMediaExplorerService>();
    final manager = playerService.trackManager;
    return SignalBuilder(
      builder: (context) {
        final audioTracks = manager.audioTracks.value;
        final activeTrackId = manager.audioTrackId.value;
        final serverStreams = explorer.audioStreams;
        final activeServerIndex = explorer.tranOpt.isOriginal
            ? -1
            : (explorer.tranOpt.audioStreamIndex ?? -1);
        return ListView(
          children: [
            if (serverStreams.isNotEmpty) ...[
              const SettingsSectionTitle('服务端流'),
              _TrackSelectGroup<int>(
                value: activeServerIndex,
                onChanged: (value) {
                  explorer.tranOpt.audioStreamIndex = value;
                  if (context.mounted) context.pop();
                  onStreamReload();
                },
                children: serverStreams.map((stream) {
                  return FSelectTile(
                    title: Text(stream.label),
                    subtitle: _streamLanguage(stream),
                    value: stream.index,
                  );
                }).toList(),
              ),
            ],
            const SettingsSectionTitle('播放器轨道'),
            _TrackSelectGroup<String>(
              value: activeTrackId,
              onChanged: (value) {
                manager.setAudioTrack(value);
                if (context.mounted) context.pop();
              },
              children: audioTracks.map((track) {
                return FSelectTile(
                  title: Text(_trackTitle(track)),
                  subtitle: _trackLanguage(track),
                  value: track.id,
                );
              }).toList(),
            ),
          ],
        );
      },
    );
  }
}

class SubtitleTrackPage extends StatelessWidget {
  const SubtitleTrackPage({
    super.key,
    required this.playerService,
    required this.onStreamReload,
  });

  final VideoPlayerService playerService;
  final VoidCallback onStreamReload;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const .only(top: 8),
        child: FTabs(
          expands: false,
          children: [
            FTabEntry(
              label: const Text('主字幕'),
              child: _SubtitleTrackTab(
                playerService: playerService,
                slot: .primary,
                onStreamReload: onStreamReload,
              ),
            ),
            FTabEntry(
              label: const Text('次字幕'),
              child: _SubtitleTrackTab(
                playerService: playerService,
                slot: .secondary,
                onStreamReload: onStreamReload,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubtitleTrackTab extends StatelessWidget {
  const _SubtitleTrackTab({
    required this.playerService,
    required this.slot,
    required this.onStreamReload,
  });

  final VideoPlayerService playerService;
  final SubtitleSlot slot;
  final VoidCallback onStreamReload;

  StreamMediaExplorerService get _explorer =>
      GetIt.I.get<StreamMediaExplorerService>();
  ConfigureService get _configure => GetIt.I.get<ConfigureService>();
  GlobalService get _globalService => GetIt.I.get<GlobalService>();

  @override
  Widget build(BuildContext context) {
    final manager = playerService.trackManager;
    return SignalBuilder(
      builder: (context) {
        final allTracks = manager.subtitleTracks.value;
        final activeTrackId = slot == .primary
            ? manager.primarySubTrackId.value
            : manager.secondarySubTrackId.value;
        final tracks = slot == .secondary
            ? allTracks.where((track) => track.id != 'auto').toList()
            : allTracks;
        final canEmbed =
            slot == .primary &&
            !_explorer.tranOpt.isOriginal &&
            _configure.transEmbedSub.value;
        final serverStreams = _explorer.subtitleStreams
            .where((stream) => stream.subtitleUrl != null || canEmbed)
            .toList();
        final activeServerIndex = _activeServerStreamIndex(
          manager,
          serverStreams,
          activeTrackId,
          canEmbed: canEmbed,
        );
        return Column(
          crossAxisAlignment: .start,
          children: [
            if (serverStreams.isNotEmpty) ...[
              const SettingsSectionTitle('服务端流'),
              _TrackSelectGroup<int>(
                value: activeServerIndex,
                onChanged: (streamIndex) {
                  _selectServerStream(context, streamIndex);
                },
                children: serverStreams.map((stream) {
                  return FSelectTile(
                    title: Text(stream.label),
                    subtitle: _streamLanguage(stream),
                    value: stream.index,
                  );
                }).toList(),
              ),
            ],
            const SettingsSectionTitle('播放器轨道'),
            _TrackSelectGroup<String>(
              value: activeTrackId,
              onChanged: (trackId) {
                slot == .primary
                    ? manager.setPrimarySubTrack(trackId)
                    : manager.setSecondarySubTrack(trackId);
                if (context.mounted) context.pop();
              },
              children: tracks.map((track) {
                return FSelectTile(
                  title: Text(_trackTitle(track)),
                  subtitle: _trackLanguage(track),
                  value: track.id,
                );
              }).toList(),
            ),
            Padding(
              padding: const .symmetric(vertical: 16),
              child: FButton(
                variant: .secondary,
                onPress: () => _pickExternalSubtitle(context),
                child: const Text('导入外部字幕'),
              ),
            ),
          ],
        );
      },
    );
  }

  int _activeServerStreamIndex(
    PlayerTrackManager manager,
    List<MediaStreamInfo> serverStreams,
    String activeTrackId, {
    required bool canEmbed,
  }) {
    if (canEmbed) return _explorer.tranOpt.subtitleStreamIndex ?? -1;
    TrackInfo? activeTrack;
    final tracks = manager.subtitleTracks.value.where(
      (t) => t.id == activeTrackId,
    );
    if (tracks.isNotEmpty) activeTrack = tracks.first;
    final externalFilename = activeTrack?.externalFilename;
    if (externalFilename == null || externalFilename.isEmpty) return -1;
    for (final stream in serverStreams) {
      if (stream.subtitleUrl == externalFilename) return stream.index;
    }
    return -1;
  }

  Future<void> _selectServerStream(
    BuildContext context,
    int streamIndex,
  ) async {
    final stream = MediaStreamInfo.findByIndex(
      _explorer.subtitleStreams,
      streamIndex,
    );
    if (stream == null) return;
    if (slot == .primary) {
      _explorer.tranOpt.subtitleStreamIndex = stream.index;
      if (!_explorer.tranOpt.isOriginal && _configure.transEmbedSub.value) {
        if (context.mounted) context.pop();
        onStreamReload();
        return;
      }
    }
    final trackId = await playerService.addServerSubtitle(stream, slot: slot);
    if (!context.mounted) return;
    if (trackId == null) {
      _globalService.showNotification('加载字幕失败');
      return;
    }
    context.pop();
  }

  Future<void> _pickExternalSubtitle(BuildContext context) async {
    try {
      final result = await FilePicker.pickFile(
        type: .custom,
        allowedExtensions: ['srt', 'ass', 'ssa', 'vtt', 'sub', 'sup'],
      );
      final path = result?.path;
      if (path == null) return;
      if (!await playerService.loadExternalSubtitle(path, slot: slot)) {
        if (context.mounted) _globalService.showNotification('加载外部字幕失败');
        return;
      }
      if (!context.mounted) return;
      _globalService.showNotification('外部字幕加载成功');
      context.pop();
    } catch (e) {
      _globalService.showNotification('加载外部字幕失败');
    }
  }
}

class _TrackSelectGroup<T> extends StatefulWidget {
  const _TrackSelectGroup({
    required this.value,
    required this.onChanged,
    required this.children,
  });

  final T value;
  final ValueChanged<T> onChanged;
  final List<FSelectTile<T>> children;

  @override
  State<_TrackSelectGroup<T>> createState() => _TrackSelectGroupState<T>();
}

class _TrackSelectGroupState<T> extends State<_TrackSelectGroup<T>> {
  late final FMultiValueNotifier<T> _controller;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _controller = FMultiValueNotifier.radio(widget.value);
  }

  @override
  void didUpdateWidget(covariant _TrackSelectGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.value.length != 1 || !_controller.contains(widget.value)) {
      _syncing = true;
      _controller.value = {widget.value};
      _syncing = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FSelectTileGroup<T>(
      control: .managedRadio(
        controller: _controller,
        onChange: (values) {
          if (_syncing || values.isEmpty) return;
          widget.onChanged(values.first);
        },
      ),
      children: widget.children,
    );
  }
}

String _trackTitle(TrackInfo t) {
  final title = VideoPlayerUtils.subtitleTitleTranslation(t.id, t.title);
  if (title != null && title.isNotEmpty) return title;
  final language = VideoPlayerUtils.subtitleLanguageTranslation(t.language);
  if (language.isNotEmpty) return language;
  return '轨道 ${t.id}';
}

Widget? _trackLanguage(TrackInfo t) {
  if (!t.isRealTrack) return null;
  final language = VideoPlayerUtils.subtitleLanguageTranslation(t.language);
  if (language.isEmpty || language == _trackTitle(t)) return null;
  return Text(language);
}

Widget? _streamLanguage(MediaStreamInfo s) {
  final language = VideoPlayerUtils.subtitleLanguageTranslation(
    s.language ?? '',
  );
  if (language.isEmpty || language == s.label) return null;
  return Text(language);
}
