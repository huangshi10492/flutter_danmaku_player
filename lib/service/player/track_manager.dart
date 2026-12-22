import 'dart:async';
import 'dart:convert';

import 'package:fldanplay/model/player.dart';
import 'package:fldanplay/model/video_info.dart';
import 'package:fldanplay/service/configure.dart';
import 'package:fldanplay/utils/log.dart';
import 'package:media_kit/media_kit.dart';
import 'package:signals_flutter/signals_flutter.dart';

enum SubtitleSlot { primary, secondary }

class PlayerTrackManager {
  PlayerTrackManager(this._configureService);

  static const String autoTrackId = 'auto';
  static const String noTrackId = 'no';

  final ConfigureService _configureService;
  final Logger _log = Logger('tracks');

  Player? _player;
  StreamSubscription<Tracks>? _tracksListen;
  final Signal<List<TrackInfo>> audioTracks = signal(const []);
  final Signal<List<TrackInfo>> subtitleTracks = signal(const []);
  final Signal<String> audioTrackId = signal(autoTrackId);
  final Signal<String> primarySubTrackId = signal(autoTrackId);
  final Signal<String> secondarySubTrackId = signal(noTrackId);
  NativePlayer? get _mpv => _player?.platform as NativePlayer?;

  void attach(Player player) {
    detach();
    _player = player;
    _tracksListen = player.stream.tracks.listen((_) => _handleTracksChanged());
  }

  void detach() {
    _tracksListen?.cancel();
    _tracksListen = null;
    _player = null;
    audioTracks.value = const [];
    subtitleTracks.value = const [];
    audioTrackId.value = autoTrackId;
    primarySubTrackId.value = noTrackId;
    secondarySubTrackId.value = noTrackId;
  }

  Future<void> _handleTracksChanged() async {
    if (_player == null) return;
    await refreshTracks();
    await _syncActiveSelections();
  }

  Future<void> refreshTracks() async {
    if (_mpv == null) return;
    try {
      final rawTracks = await _queryTracks(_mpv!);
      audioTracks.value = _buildTracks(rawTracks, 'audio');
      subtitleTracks.value = _buildTracks(rawTracks, 'sub');
    } catch (e, t) {
      _log.warn('refreshTracks', '读取轨道列表失败', error: e, stackTrace: t);
      return;
    }
  }

  Future<List<Map<String, dynamic>>> _queryTracks(NativePlayer mpv) async {
    final value = await mpv.getProperty('track-list');
    if (value.trim().isEmpty) return const [];
    final decoded = jsonDecode(value);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  List<TrackInfo> _buildTracks(List<Map<String, dynamic>> raws, String type) {
    final tracks = <TrackInfo>[
      const TrackInfo(id: autoTrackId),
      const TrackInfo(id: noTrackId),
    ];
    for (final raw in raws) {
      if (raw['type'] != type) continue;
      final id = raw['id']?.toString();
      if (id == null || id.isEmpty) continue;
      tracks.add(
        TrackInfo(
          id: id,
          title: raw['title']?.toString() ?? '',
          language: raw['lang']?.toString() ?? '',
          externalFilename: raw['external-filename']?.toString(),
        ),
      );
    }
    return tracks;
  }

  Future<void> loadTracks() async {
    if (_mpv == null) return;
    await _mpv!.setProperty('secondary-sid', noTrackId);
    await refreshTracks();
    await _syncActiveSelections();
    if (_configureService.autoAudioLanguage.value) {
      TrackInfo? jpnTrack;
      for (final track in audioTracks.value) {
        if (track.language.toLowerCase().contains('jpn')) {
          jpnTrack = track;
          break;
        }
      }
      if (jpnTrack != null) await setAudioTrack(jpnTrack.id);
    }
    final autoLanguage = _configureService.autoLanguage.value;
    if (autoLanguage != 0) {
      final keywords = autoLanguage == 1
          ? const ['simplified', '简体', 'zh-hans']
          : const ['traditional', '繁体', 'zh-hant'];
      TrackInfo? match;
      for (final track in subtitleTracks.value) {
        if (!track.isRealTrack) continue;
        final text = '${track.title} ${track.language}'.toLowerCase();
        if (keywords.any(text.contains)) {
          match = track;
          break;
        }
      }
      if (match != null) await setPrimarySubTrack(match.id);
    }
    await _syncActiveSelections();
  }

  Future<String> _readSelection(String property) async {
    if (_mpv == null) return noTrackId;
    try {
      final raw = (await _mpv!.getProperty(property)).trim();
      if (raw.isEmpty || raw == 'no' || raw == 'false') return noTrackId;
      return raw;
    } catch (e, t) {
      _log.warn('_readSelection', '读取属性 $property 失败', error: e, stackTrace: t);
      return noTrackId;
    }
  }

  Future<void> _syncActiveSelections() async {
    if (_player == null) return;
    audioTrackId.value = await _readSelection('aid');
    primarySubTrackId.value = await _readSelection('sid');
    secondarySubTrackId.value = await _readSelection('secondary-sid');
  }

  bool _containsTrack(List<TrackInfo> tracks, String trackId) =>
      tracks.any((track) => track.id == trackId);

  bool _isRealTrackId(String id) => id != autoTrackId && id != noTrackId;

  Future<void> setAudioTrack(String trackId) async {
    if (_mpv == null) return;
    if (!_containsTrack(audioTracks.value, trackId)) {
      _log.warn('setAudioTrack', '未知音频轨道: $trackId');
      return;
    }
    try {
      await _mpv!.setProperty('aid', trackId);
      await _syncActiveSelections();
      _log.info('setAudioTrack', '切换音频轨道: ${audioTrackId.value}');
    } catch (e, t) {
      _log.error('setAudioTrack', '切换音频轨道失败', error: e, stackTrace: t);
    }
  }

  Future<void> setPrimarySubTrack(String trackId) async {
    final mpv = _mpv;
    if (mpv == null) return;
    if (!_containsTrack(subtitleTracks.value, trackId)) {
      _log.warn('setPrimarySubTrack', '未知主字幕轨道: $trackId');
      return;
    }
    try {
      if (_isRealTrackId(trackId) && trackId == secondarySubTrackId.value) {
        final previousPrimary = primarySubTrackId.value;
        await mpv.setProperty('secondary-sid', noTrackId);
        await mpv.setProperty('sid', trackId);
        if (_isRealTrackId(previousPrimary) && previousPrimary != trackId) {
          await mpv.setProperty('secondary-sid', previousPrimary);
        }
        await _syncActiveSelections();
        _log.info(
          'setPrimarySubTrack',
          '主字幕与次字幕交换，主字幕: $trackId，次字幕: $previousPrimary',
        );
      } else {
        await mpv.setProperty('sid', trackId);
        await _syncActiveSelections();
        _log.info('setPrimarySubTrack', '切换主字幕: ${primarySubTrackId.value}');
      }
    } catch (e, t) {
      _log.error('setPrimarySubTrack', '切换主字幕失败', error: e, stackTrace: t);
    }
  }

  Future<void> setSecondarySubTrack(String trackId) async {
    final mpv = _mpv;
    if (mpv == null) return;
    if (trackId == autoTrackId) trackId = noTrackId;
    if (!_containsTrack(subtitleTracks.value, trackId)) {
      _log.warn('setSecondarySubTrack', '未知次字幕轨道: $trackId');
      return;
    }
    try {
      if (_isRealTrackId(trackId) && trackId == primarySubTrackId.value) {
        final previousSecondary = secondarySubTrackId.value;
        await mpv.setProperty('secondary-sid', noTrackId);
        await mpv.setProperty(
          'sid',
          previousSecondary == autoTrackId ? noTrackId : previousSecondary,
        );
        await mpv.setProperty('secondary-sid', trackId);
        await _syncActiveSelections();
        _log.info(
          'setSecondarySubTrack',
          '主字幕与次字幕交换，主字幕: $previousSecondary，次字幕: $trackId',
        );
      } else {
        await mpv.setProperty('secondary-sid', trackId);
        await _syncActiveSelections();
        _log.info(
          'setSecondarySubTrack',
          '切换次字幕: ${secondarySubTrackId.value}',
        );
      }
    } catch (e, t) {
      _log.error('setSecondarySubTrack', '切换次字幕失败', error: e, stackTrace: t);
    }
  }

  Future<String?> addExternalSubtitle(
    ExternalSubtitle subtitle, {
    SubtitleSlot slot = .primary,
  }) async {
    final mpv = _mpv;
    if (mpv == null) return null;
    try {
      var trackId = await _findSubTrackIdByUrl(mpv, subtitle.url);
      if (trackId == null) {
        final beforeIds = (await _queryTracks(mpv))
            .where((track) => track['type'] == 'sub')
            .map((track) => track['id']?.toString())
            .whereType<String>()
            .toSet();
        await mpv.command([
          'sub-add',
          subtitle.url,
          'auto',
          subtitle.title,
          subtitle.language ?? 'external',
        ]);
        trackId = await _findNewSubTrackId(mpv, beforeIds, subtitle.url);
      }
      if (trackId == null) {
        _log.warn('addExternalSubtitle', '无法确定新增字幕轨道: ${subtitle.url}');
        return null;
      }
      await refreshTracks();
      await (slot == .primary
          ? setPrimarySubTrack(trackId)
          : setSecondarySubTrack(trackId));
      return trackId;
    } catch (e, t) {
      _log.error(
        'addExternalSubtitle',
        '加载外部字幕失败: ${subtitle.url}',
        error: e,
        stackTrace: t,
      );
      return null;
    }
  }

  Future<String?> _findSubTrackIdByUrl(NativePlayer mpv, String url) async {
    final tracks = await _queryTracks(mpv);
    for (final track in tracks) {
      if (track['type'] != 'sub') continue;
      if (track['external-filename']?.toString() != url) continue;
      final id = track['id']?.toString();
      if (id != null && id.isNotEmpty) return id;
    }
    return null;
  }

  Future<String?> _findNewSubTrackId(
    NativePlayer mpv,
    Set<String> beforeIds,
    String url,
  ) async {
    final tracks = await _queryTracks(mpv);
    final subtitleTracks = tracks.where((t) => t['type'] == 'sub').toList();
    for (final track in subtitleTracks) {
      final id = track['id']?.toString();
      if (id == null || beforeIds.contains(id)) continue;
      if (track['external-filename']?.toString() == url) return id;
    }
    for (final track in subtitleTracks) {
      final id = track['id']?.toString();
      if (id != null && !beforeIds.contains(id)) return id;
    }
    return null;
  }
}
