import 'dart:ui';

import 'package:dpad/dpad.dart';
import 'package:fldanplay/model/history.dart';
import 'package:fldanplay/model/stream_media.dart';
import 'package:fldanplay/page/stream_media/info_card.dart';
import 'package:fldanplay/router.dart';
import 'package:fldanplay/service/configure.dart';
import 'package:fldanplay/service/global.dart';
import 'package:fldanplay/service/offline_cache.dart';
import 'package:fldanplay/service/stream_media_explorer.dart';
import 'package:fldanplay/utils/crypto_utils.dart';
import 'package:fldanplay/utils/dialog.dart';
import 'package:fldanplay/utils/focus_state.dart';
import 'package:fldanplay/utils/toast.dart';
import 'package:fldanplay/widget/context_menu.dart';
import 'package:fldanplay/widget/error_refresh.dart';
import 'package:fldanplay/widget/network_image.dart';
import 'package:fldanplay/widget/video_item.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forui/forui.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:signals_flutter/signals_flutter.dart';

class StreamMediaDetailPage extends StatefulWidget {
  final MediaItem mediaItem;
  final bool enableHero;

  const StreamMediaDetailPage({
    super.key,
    required this.mediaItem,
    this.enableHero = true,
  });

  @override
  State<StreamMediaDetailPage> createState() => _StreamMediaDetailPageState();
}

class _StreamMediaDetailPageState extends State<StreamMediaDetailPage>
    with WidgetsBindingObserver {
  final StreamMediaExplorerService _service = GetIt.I
      .get<StreamMediaExplorerService>();
  final OfflineCacheService _offlineCacheService = GetIt.I
      .get<OfflineCacheService>();

  MediaDetail? _mediaDetail;
  SeasonInfo? _selectedSeason;
  String? _lastFocusedSeasonId;
  ResumeItem? _continueItem;
  bool _isLoading = true;
  String? _error;
  final Map<String, int> _refreshMap = {};
  final Map<String, FocusNode> _seasonFocusNodes = {};
  late FocusState _focusState;
  final Signal<bool> _isPlaying = signal(false);
  bool get _showContinueSection =>
      _service.useRemoteHistory && _continueItem != null;
  bool get _dpadEnabled => GetIt.I.get<ConfigureService>().dpadEnable.value;

  @override
  void initState() {
    super.initState();
    _initialize();
    GetIt.I.get<GlobalService>().updateListener = refreshItem;
    WidgetsBinding.instance.addObserver(this);
    _focusState = FocusState(context);
    FocusManager.instance.addListener(_focusState.handleFocusChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _focusState.didChangeAppLifecycleState(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeListener(_focusState.handleFocusChanged);
    for (final node in _seasonFocusNodes.values) {
      node.dispose();
    }
    _seasonFocusNodes.clear();
    GetIt.I.get<GlobalService>().updateListener = null;
    super.dispose();
  }

  Future<void> _initialize() async {
    await Future.wait([_loadMediaDetail(), _loadContinueItem()]);
  }

  void refreshItem(String uniqueKey) {
    _loadContinueItem();
    setState(() {
      _refreshMap[uniqueKey] = (_refreshMap[uniqueKey] ?? 0) + 1;
    });
  }

  Future<void> _loadMediaDetail() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });
      final detail = await _service.getMediaDetail(widget.mediaItem.id);
      if (!mounted) return;
      setState(() {
        _mediaDetail = detail;
        _isLoading = false;
        _selectedSeason = detail.seasons.isEmpty ? null : detail.seasons.first;
      });
      if (_selectedSeason != null) await _loadEpisodes(_selectedSeason!);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _selectSeason(SeasonInfo season) {
    if (_selectedSeason?.id == season.id) return;
    setState(() => _selectedSeason = season);
    _loadEpisodes(season);
  }

  Future<void> _loadEpisodes(
    SeasonInfo season, {
    bool forceRefresh = false,
  }) async {
    await _service.getEpisodes(
      season.id,
      _mediaDetail?.type ?? .movie,
      forceRefresh: forceRefresh,
    );
  }

  Future<void> _loadContinueItem() async {
    if (_service.useRemoteHistory != true) return;
    try {
      final items = await _service.fetchResumeItems(
        parentId: widget.mediaItem.id,
      );
      if (!mounted) return;
      setState(() {
        _continueItem = items.isEmpty ? null : items.first;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleFavorite() async {
    if (!_service.useRemoteHistory) return;
    final mediaDetail = _mediaDetail;
    if (mediaDetail == null) return;
    final nextValue = !mediaDetail.isFavorite;
    try {
      await _service.setFavorite(widget.mediaItem.id, nextValue);
      if (!mounted) return;
      setState(() {
        _mediaDetail = mediaDetail.copyWith(isFavorite: nextValue);
      });
    } catch (e) {
      showToast(
        level: 3,
        title: nextValue ? '收藏失败' : '取消收藏失败',
        description: e.toString(),
      );
    }
  }

  Future<void> _playContinueItem() async {
    final item = _continueItem;
    if (item == null || _isPlaying.value) return;
    _isPlaying.value = true;
    try {
      final videoInfo = await _service.item2VideoInfo(item.id);
      if (!mounted) return;
      final location = Uri(path: videoPlayerPath);
      await context.push(location.toString(), extra: videoInfo);
    } catch (e) {
      showToast(level: 3, title: '播放失败', description: e.toString());
    } finally {
      _isPlaying.value = false;
    }
  }

  Future<void> _onPlayEpisode(SeasonInfo season, int index) async {
    if (_isPlaying.value) return;
    _isPlaying.value = true;
    try {
      final videoInfo = await _service.season2VideoInfo(season.id, index);
      if (mounted) {
        final location = Uri(path: videoPlayerPath);
        context.push(location.toString(), extra: videoInfo);
      }
    } catch (e) {
      showToast(level: 3, title: '播放失败', description: e.toString());
    } finally {
      _isPlaying.value = false;
    }
  }

  void _onDownloadEpisode(SeasonInfo season, int index) async {
    _service.selectPlaybackSeason(season.id);
    final videoInfo = await _service.getVideoInfo(index, isFile: true);
    _offlineCacheService.startDownload(videoInfo);
    showToast(title: '${videoInfo.name}已加入离线缓存');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          RefreshIndicator(
            edgeOffset: kToolbarHeight,
            onRefresh: () async {
              if (_selectedSeason != null) {
                await _loadEpisodes(_selectedSeason!, forceRefresh: true);
              }
            },
            child: CustomScrollView(
              slivers: [
                SliverAppBar.medium(
                  title: Text(
                    widget.mediaItem.name,
                    style: context.theme.typography.body.lg.copyWith(
                      height: 1.2,
                    ),
                  ),
                  scrolledUnderElevation: 0,
                  stretch: true,
                  centerTitle: false,
                  expandedHeight: 250 + kToolbarHeight,
                  flexibleSpace: FlexibleSpaceBar(
                    collapseMode: .pin,
                    background: Stack(
                      children: [
                        Positioned.fill(bottom: 16, child: _buildbackground()),
                        SafeArea(
                          bottom: false,
                          child: HeroMode(
                            enabled: widget.enableHero,
                            child: Padding(
                              padding: const .only(bottom: 4),
                              child: StreamMediaInfoCard(
                                title: widget.mediaItem.name,
                                mediaId: widget.mediaItem.id,
                                imageUrl:
                                    widget.mediaItem.imageUrl ??
                                    _mediaDetail?.imageUrl ??
                                    '',
                                headers: _service.headers,
                                isLoading: _isLoading,
                                showFavoriteAction: _service.useRemoteHistory,
                                isFavorite: _mediaDetail?.isFavorite ?? false,
                                mediaDetail: _mediaDetail,
                                onToggleFavorite: _toggleFavorite,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showContinueSection)
                  SliverToBoxAdapter(
                    child: SafeArea(
                      top: false,
                      bottom: false,
                      child: Center(
                        child: _focusSeasonOn(
                          .arrowDown,
                          _buildContinueSection(),
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: SafeArea(
                    top: false,
                    bottom: false,
                    child: _buildSeasonSection(),
                  ),
                ),
                _error != null
                    ? SliverToBoxAdapter(
                        child: ErrorRefresh(
                          error: _error!,
                          onRefresh: _initialize,
                        ),
                      )
                    : SliverSafeArea(
                        top: false,
                        sliver: _buildEpisodes(_selectedSeason),
                      ),
              ],
            ),
          ),
          SignalBuilder(
            builder: (context) {
              if (!_isPlaying.value) return const SizedBox.shrink();
              return Container(
                color: Colors.black45,
                child: const Center(child: CircularProgressIndicator()),
              );
            },
          ),
        ],
      ),
    );
  }

  // 强制进入季度区域。
  Widget _focusSeasonOn(LogicalKeyboardKey key, Widget child) {
    if (!_dpadEnabled) return child;
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent || event.logicalKey != key) return .ignored;
        final target = _seasonFocusNodes[_selectedSeason?.id];
        if (target == null) return .ignored;
        final dpad = Dpad.of(context);
        if (!dpad.requestFocus(target)) return .ignored;
        dpad.ensureVisible(node: target);
        return .handled;
      },
      child: child,
    );
  }

  Widget _buildSeasonSection() {
    final seasons = _mediaDetail?.seasons ?? const [];
    if (seasons.isEmpty) return const SizedBox.shrink();
    final selectedId = _selectedSeason?.id;
    return Padding(
      padding: const .fromLTRB(12, 4, 12, 2),
      child: Wrap(
        spacing: 8,
        children: [
          ...seasons.map((s) => _buildSeasonItem(s, s.id == selectedId)),
          _buildEpisodeGridButton(),
        ],
      ),
    );
  }

  Widget _buildEpisodeGridButton() {
    return FButton.icon(
      onPress: () {
        final season = _selectedSeason;
        if (season == null) return;
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          requestFocus: true,
          builder: (context) => _EpisodeGridSheet(
            season: season,
            mediaType: _mediaDetail?.type ?? .series,
            onEpisodeSelected: (index) => _onPlayEpisode(season, index),
          ),
        );
      },
      child: Padding(
        padding: .all(2),
        child: Icon(FLucideIcons.layoutGrid, size: 20),
      ),
    );
  }

  Widget _buildSeasonItem(SeasonInfo season, bool selected) {
    final shape = RoundedRectangleBorder(
      side: BorderSide(
        color: selected
            ? context.theme.colors.primary
            : context.theme.colors.border,
        width: context.theme.style.borderWidth,
      ),
      borderRadius: context.theme.style.borderRadius.md,
    );
    final node = _seasonFocusNodes.putIfAbsent(
      season.id,
      () => FocusNode(debugLabel: 'season-${season.id}'),
    );
    if (selected && _lastFocusedSeasonId != season.id) {
      _lastFocusedSeasonId = season.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_dpadEnabled || !mounted || node.context == null) return;
        node.requestFocus();
      });
    }
    return FButton.icon(
      focusNode: node,
      style: .delta(decoration: .delta([.all(.shapeDelta(shape: shape))])),
      onPress: () => _selectSeason(season),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 70, maxWidth: 220),
        child: Text(
          season.name,
          maxLines: 1,
          textAlign: .center,
          overflow: .ellipsis,
          style: context.theme.typography.body.sm.copyWith(
            color: selected ? context.theme.colors.primary : null,
          ),
        ),
      ),
    );
  }

  Widget _buildEpisodes(SeasonInfo? season) {
    if (season == null) return const SliverToBoxAdapter();
    return SignalBuilder(
      builder: (context) {
        final state = _service.getEpisodeState(season.id);
        return state.map<Widget>(
          data: (episodes) => episodes.isEmpty
              ? const SliverToBoxAdapter(child: Center(child: Text('暂无集数')))
              : SliverList.builder(
                  itemCount: episodes.length,
                  itemBuilder: (context, index) {
                    final item = _buildEpisode(index, season, episodes[index]);
                    return index == 0 ? _focusSeasonOn(.arrowUp, item) : item;
                  },
                ),
          error: (error) => SliverToBoxAdapter(
            child: ErrorRefresh(
              error: error.toString(),
              onRefresh: () => _loadEpisodes(season, forceRefresh: true),
            ),
          ),
          loading: () => const SliverToBoxAdapter(
            child: Center(child: CircularProgressIndicator()),
          ),
        );
      },
    );
  }

  Widget _buildContinueSection() {
    if (_isLoading) return const SizedBox.shrink();
    final item = _continueItem;
    if (item == null) return const SizedBox.shrink();
    final uniqueKey = CryptoUtils.generateVideoUniqueKey(
      item.id,
      storageKey: _service.storage?.uniqueKey,
    );
    final positionMs = (item.playbackPositionTicks / 10000).round();
    final durationMs = ((item.runTimeTicks ?? 0) / 10000).round();
    _refreshMap[uniqueKey] ??= 0;
    final refreshKey = _refreshMap[uniqueKey]!;
    final history = History(
      uniqueKey: uniqueKey,
      duration: durationMs,
      position: positionMs,
      url: item.id,
      type: HistoriesType.streamMediaStorage,
      storageKey: _service.storage?.uniqueKey,
      updateTime: item.lastPlayedDate?.millisecondsSinceEpoch ?? 0,
      name: item.name,
      subtitle: item.subtitle,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1000),
      child: VideoItem(
        history: history,
        coutinue: true,
        uniqueKey: uniqueKey,
        name: item.name,
        onPress: _playContinueItem,
        refreshKey: refreshKey,
        imageUrl: item.imageUrl,
        headers: _service.headers,
        items: [
          playedItem(item.id, false, _loadContinueItem),
          historyItem(item.id),
        ],
      ),
    );
  }

  Widget _buildbackground() {
    return IgnorePointer(
      child: Opacity(
        opacity: 0.4,
        child: LayoutBuilder(
          builder: (context, boxConstraints) {
            return ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: ShaderMask(
                shaderCallback: (Rect bounds) {
                  return LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white, Colors.transparent],
                    stops: [0.7, 1],
                  ).createShader(bounds);
                },
                child: NetworkImageWidget(
                  url:
                      widget.mediaItem.imageUrl ?? _mediaDetail?.imageUrl ?? '',
                  headers: _service.headers,
                  width: boxConstraints.maxWidth,
                  height: boxConstraints.maxHeight,
                  radius: 0,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildEpisode(int index, SeasonInfo season, EpisodeInfo episode) {
    final uniqueKey = CryptoUtils.generateVideoUniqueKey(
      episode.id,
      storageKey: _service.storage?.uniqueKey,
    );
    _refreshMap[uniqueKey] ??= 0;
    final refreshKey = _refreshMap[uniqueKey]!;
    final history = _service.getHistory(episode);
    return VideoItem(
      key: ValueKey(uniqueKey),
      history: history,
      uniqueKey: uniqueKey,
      refreshKey: refreshKey,
      imageUrl: episode.imageUrl,
      headers: _service.headers,
      name: episode.name,
      getDanmakuMatchInfo: () => _service.getDanmakuMatchInfo(episode.id),
      subtitle: episode.subtitle,
      onPress: () => _onPlayEpisode(season, index),
      played: episode.userData?.played ?? false,
      items: [
        .new(
          icon: FLucideIcons.download,
          title: '离线保存',
          onPress: () => _onDownloadEpisode(season, index),
        ),
        if (episode.userData != null)
          playedItem(episode.id, episode.userData!.played, () {
            setState(() {
              episode.userData!.played = !episode.userData!.played;
            });
          }),
        if (history != null) historyItem(episode.id),
      ],
    );
  }

  ContextMenuItem playedItem(String itemId, bool played, Function() call) {
    return .new(
      icon: played ? FLucideIcons.circleX : FLucideIcons.circleCheck,
      title: played ? '未观看' : '已观看',
      onPress: () {
        _service.setPlayed(itemId, !played);
        call.call();
      },
    );
  }

  ContextMenuItem historyItem(String itemId) {
    return .new(
      icon: FLucideIcons.trash,
      variant: .destructive,
      title: '删除历史记录',
      onPress: () {
        showConfirmDialog(
          context,
          title: '删除历史记录',
          content: '是否删除观看历史？',
          onConfirm: () {
            _service.removeHistory(itemId);
          },
          confirmText: '删除',
          destructive: true,
        );
      },
    );
  }
}

class _EpisodeGridSheet extends StatelessWidget {
  final SeasonInfo season;
  final MediaType mediaType;
  final ValueChanged<int> onEpisodeSelected;

  const _EpisodeGridSheet({
    required this.season,
    required this.mediaType,
    required this.onEpisodeSelected,
  });

  @override
  Widget build(BuildContext context) {
    final service = GetIt.I.get<StreamMediaExplorerService>();
    return SafeArea(
      top: false,
      child: SignalBuilder(
        builder: (context) {
          final state = service.getEpisodeState(season.id);
          return state.map<Widget>(
            data: (episodes) => _buildContent(context, episodes),
            error: (error) => SizedBox(
              height: 200,
              child: ErrorRefresh(
                error: error.toString(),
                onRefresh: () {
                  service
                      .getEpisodes(season.id, mediaType, forceRefresh: true)
                      .catchError((_) => const <EpisodeInfo>[]);
                },
              ),
            ),
            loading: () => const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, List<EpisodeInfo> episodes) {
    final typography = context.theme.typography;
    final title = season.name.isEmpty ? '选集' : season.name;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        Padding(
          padding: const .symmetric(horizontal: 16),
          child: Text(
            title,
            maxLines: 1,
            overflow: .ellipsis,
            style: typography.body.lg,
          ),
        ),
        if (episodes.isEmpty)
          const Padding(
            padding: .all(32),
            child: Center(child: Text('暂无集数')),
          )
        else
          DpadRegion(
            horizontalEdge: .wrap,
            child: GridView.builder(
              shrinkWrap: true,
              padding: const .all(8),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 50,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1,
              ),
              itemCount: episodes.length,
              itemBuilder: (c, i) => _buildEpisodeButton(c, episodes[i], i),
            ),
          ),
      ],
    );
  }

  Widget _buildEpisodeButton(
    BuildContext context,
    EpisodeInfo episode,
    int index,
  ) {
    final watched = episode.userData?.played ?? false;
    final number = episode.indexNumber ?? index + 1;
    return FButton(
      variant: watched ? .primary : .outline,
      onPress: () {
        Navigator.of(context).pop();
        onEpisodeSelected(index);
      },
      child: Text('$number'),
    );
  }
}
