import 'package:dpad/dpad.dart';
import 'package:fldanplay/model/storage2.dart';
import 'package:fldanplay/model/stream_media.dart';
import 'package:fldanplay/page/stream_media/filter_sheet.dart';
import 'package:fldanplay/router.dart';
import 'package:fldanplay/service/configure.dart';
import 'package:fldanplay/service/storage.dart';
import 'package:fldanplay/service/stream_media_explorer.dart';
import 'package:fldanplay/utils/focus_state.dart';
import 'package:fldanplay/utils/toast.dart';
import 'package:fldanplay/widget/network_image.dart';
import 'package:fldanplay/widget/smart_ellipsis_text.dart';
import 'package:fldanplay/widget/sys_app_bar.dart';
import 'package:fldanplay/widget/tappable.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forui/forui.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:signals_flutter/signals_flutter.dart';
import 'package:skeletonizer/skeletonizer.dart';

class StreamMediaExplorerPage extends StatefulWidget {
  final String storageKey;
  const StreamMediaExplorerPage({super.key, required this.storageKey});

  @override
  State<StreamMediaExplorerPage> createState() =>
      _StreamMediaExplorerPageState();
}

class _StreamMediaExplorerPageState extends State<StreamMediaExplorerPage>
    with WidgetsBindingObserver {
  final storageService = GetIt.I.get<StorageService>();
  final streamMediaExplorerService = GetIt.I.get<StreamMediaExplorerService>();
  final Signal<bool> _librariesExpanded = signal(false);
  final ScrollController _resumeScrollController = ScrollController();
  Storage2? storage;
  String? _error;
  List<ResumeItem> _resumeItems = const [];
  final Map<String, FocusNode> _libraryFocusNodes = {};
  String? _lastFocusedLibraryId;
  late FocusState _focusState;
  bool get _dpadEnabled => GetIt.I.get<ConfigureService>().dpadEnable.value;

  @override
  void initState() {
    super.initState();
    _focusState = FocusState(context);
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_focusState.handleFocusChanged);
    _initializePage();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _focusState.didChangeAppLifecycleState(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeListener(_focusState.handleFocusChanged);
    _resumeScrollController.dispose();
    _libraryFocusNodes.forEach((key, node) => node.dispose());
    super.dispose();
  }

  void _requestLibraryFocus(FocusNode focusNode) {
    if (!_dpadEnabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && focusNode.context != null) focusNode.requestFocus();
    });
  }

  Future<void> _initializePage() async {
    try {
      final currentStorage = storageService.get(widget.storageKey);
      if (currentStorage == null || currentStorage is! StreamStorage) {
        setState(() {
          _error = '媒体库不存在';
        });
        return;
      }
      if (currentStorage.token.isEmpty) {
        setState(() {
          _error = '请先编辑媒体库并登录';
        });
        return;
      }
      final provider = await createStreamMediaExplorerProvider(currentStorage);
      if (provider == null) {
        setState(() {
          storage = currentStorage;
          _error = '不支持的媒体库类型';
        });
        return;
      }
      streamMediaExplorerService.setProvider(provider, currentStorage);
      setState(() {
        storage = currentStorage;
        _error = null;
      });
      await streamMediaExplorerService.loadLibraries();
      await _loadResumeItems();
    } catch (e) {
      setState(() {
        _error = '初始化失败: $e';
      });
    }
  }

  void _openFilterSheet() {
    showModalBottomSheet(
      isScrollControlled: true,
      useSafeArea: true,
      context: context,
      builder: (context) {
        return AnimatedPadding(
          padding: .only(bottom: MediaQuery.of(context).viewInsets.bottom),
          duration: Duration.zero,
          child: Container(
            decoration: BoxDecoration(
              color: context.theme.colors.background,
              borderRadius: const .only(
                topLeft: .circular(8),
                topRight: .circular(8),
              ),
            ),
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.8,
              minChildSize: 0.4,
              builder: (context, scrollController) {
                return SingleChildScrollView(
                  controller: scrollController,
                  child: Padding(
                    padding: const .all(16),
                    child: StreamMediaFilterSheet(),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyPrefix() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: .circular(4),
        color: const Color.fromARGB(255, 25, 25, 25),
      ),
      width: double.infinity,
      height: double.infinity,
      child: const Center(
        child: Icon(Icons.play_circle_outline, size: 50, color: Colors.grey),
      ),
    );
  }

  Widget _focusLibraryOn(LogicalKeyboardKey key, Widget child) {
    if (!_dpadEnabled) return child;
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent || event.logicalKey != key) return .ignored;
        final target = _libraryFocusNodes[_lastFocusedLibraryId];
        if (target == null) return .ignored;
        final dpad = Dpad.of(context);
        if (!dpad.requestFocus(target)) return .ignored;
        dpad.ensureVisible(node: target);
        return .handled;
      },
      child: child,
    );
  }

  Widget _buildLibraryItem(CollectionItem library, bool selected) {
    final focusNode = _libraryFocusNodes.putIfAbsent(
      library.id,
      () => FocusNode(debugLabel: 'library-${library.id}'),
    );
    if (selected && _lastFocusedLibraryId != library.id) {
      _lastFocusedLibraryId = library.id;
      _requestLibraryFocus(focusNode);
    }
    final shape = RoundedRectangleBorder(
      side: BorderSide(
        color: selected
            ? context.theme.colors.primary
            : context.theme.colors.border,
        width: context.theme.style.borderWidth,
      ),
      borderRadius: context.theme.style.borderRadius.md,
    );
    return FButton.icon(
      focusNode: focusNode,
      style: .delta(decoration: .delta([.all(.shapeDelta(shape: shape))])),
      onPress: () => streamMediaExplorerService.libraryId.value = library.id,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 70),
        child: Text(
          library.name,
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

  Widget _buildLibraryToggle() {
    return FButton.icon(
      onPress: () => _librariesExpanded.value = !_librariesExpanded.value,
      child: SignalBuilder(
        builder: (context) => AnimatedRotation(
          turns: _librariesExpanded.value ? 0.5 : 0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          child: const Icon(Icons.chevron_right, size: 24),
        ),
      ),
    );
  }

  Widget _buildAnimatedLibraryItem({
    Key? key,
    required Widget child,
    required bool visible,
  }) {
    return TweenAnimationBuilder<double>(
      key: key,
      tween: Tween(end: visible ? 1 : 0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      child: child,
      builder: (context, value, child) {
        return ExcludeFocus(
          excluding: !visible,
          child: IgnorePointer(
            ignoring: !visible,
            child: ClipRect(
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: value,
                heightFactor: value,
                child: Opacity(
                  opacity: value,
                  child: Padding(padding: .all(4), child: child),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLibrarySection() {
    return SignalBuilder(
      builder: (context) {
        final librariesState = streamMediaExplorerService.libraries.value;
        final activeLibraryId = streamMediaExplorerService.libraryId.value;
        return librariesState.map(
          data: (libraries) {
            return SignalBuilder(
              builder: (context) => Wrap(
                crossAxisAlignment: .center,
                children: [
                  ...libraries.map((library) {
                    final selected = activeLibraryId == library.id;
                    return _buildAnimatedLibraryItem(
                      key: ValueKey('library-${library.id}'),
                      visible:
                          selected ||
                          _librariesExpanded.value ||
                          library.id == '',
                      child: _buildLibraryItem(library, selected),
                    );
                  }),
                  if (libraries.length > 1)
                    Padding(
                      padding: const .all(4),
                      child: _buildLibraryToggle(),
                    ),
                ],
              ),
            );
          },
          error: (error, stack) {
            return OutlinedButton(
              onPressed: streamMediaExplorerService.loadLibraries,
              child: const Text('重试'),
            );
          },
          loading: () {
            return Skeletonizer(
              enabled: true,
              child: Wrap(
                crossAxisAlignment: .center,
                children: [
                  Padding(
                    padding: const .all(4),
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 100),
                      decoration: BoxDecoration(
                        borderRadius: .circular(8),
                        border: .all(color: context.theme.colors.border),
                      ),
                      child: Padding(
                        padding: const .symmetric(horizontal: 16, vertical: 8),
                        child: Text(
                          "加载中...",
                          textAlign: .center,
                          style: context.theme.typography.body.sm,
                        ),
                      ),
                    ),
                  ),
                  Skeleton.shade(child: _buildLibraryToggle()),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMediaCard(MediaItem mediaItem) {
    final unplayedItemCount = streamMediaExplorerService.useRemoteHistory
        ? mediaItem.userData?.unplayedItemCount ?? 0
        : 0;
    final showUnplayedBadge = unplayedItemCount > 0;
    final unplayedBadgeText = unplayedItemCount > 99
        ? '99+'
        : '$unplayedItemCount';
    return Tappable(
      key: ValueKey('media-${mediaItem.id}'),
      onPress: () {
        context.push(streamMediaDetailPath, extra: mediaItem);
      },
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          AspectRatio(
            aspectRatio: 0.7,
            child: LayoutBuilder(
              builder: (context, boxConstraints) {
                final double maxWidth = boxConstraints.maxWidth;
                final double maxHeight = boxConstraints.maxHeight;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: Hero(
                        transitionOnUserGestures: true,
                        flightShuttleBuilder: heroFlightShuttleBuilder,
                        tag: mediaItem.id,
                        child: NetworkImageWidget(
                          url: mediaItem.imageUrl ?? '',
                          headers: streamMediaExplorerService.headers,
                          width: maxWidth,
                          height: maxHeight,
                          radius: maxWidth / 25,
                          errorWidget: _buildEmptyPrefix(),
                        ),
                      ),
                    ),
                    if (showUnplayedBadge)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: FBadge(
                          style: .delta(padding: .value(.zero)),
                          child: Container(
                            height: 20,
                            constraints: BoxConstraints(minWidth: 20),
                            alignment: .center,
                            padding: .all(2),
                            child: Text(
                              unplayedBadgeText,
                              style: TextStyle(fontSize: 12, height: 1),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const .fromLTRB(2, 4, 2, 0),
            child: Text(
              mediaItem.name,
              style: context.theme.typography.body.xs.copyWith(
                fontSize: 15,
                height: 1.1,
              ),
              maxLines: 2,
              overflow: .ellipsis,
              textAlign: .center,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadResumeItems() async {
    if (streamMediaExplorerService.useRemoteHistory != true) return;
    try {
      final items = await streamMediaExplorerService.fetchResumeItems();
      if (!mounted) return;
      setState(() => _resumeItems = items);
    } catch (e) {
      showToast(level: 3, title: '加载继续观看失败', description: e.toString());
    }
  }

  Future<void> _refreshPage() async {
    if (storage == null || _error != null) {
      await _initializePage();
      return;
    }
    try {
      await streamMediaExplorerService.loadLibraries();
      await Future.wait([
        streamMediaExplorerService.refresh(),
        _loadResumeItems(),
      ]);
    } catch (e) {
      showToast(level: 3, title: '刷新失败', description: e.toString());
    }
  }

  void _openResumeDetail(ResumeItem item) {
    if (item.seriesId == null) return;
    final detailItem = MediaItem(
      id: item.seriesId!,
      name: item.seriesName ?? item.name,
      type: item.seriesName?.isNotEmpty == true ? MediaType.series : item.type,
      imageUrl: item.fallbackImageUrl,
    );
    final location = Uri(
      path: streamMediaDetailPath,
      queryParameters: const {'enableHero': 'false'},
    );
    context.push(location.toString(), extra: detailItem).then((_) {
      streamMediaExplorerService.refresh();
      _loadResumeItems();
    });
  }

  Widget _buildContinuePlaybackCard(ResumeItem item, width) {
    final subtitleStyle =
        context.theme.tileStyles.base.contentStyle.subtitleTextStyle.base;
    final title = item.name;
    final subtitle = item.subtitle;
    final imageUrl = item.imageUrl ?? item.fallbackImageUrl;
    final positionMs = (item.playbackPositionTicks / 10000).round();
    final durationMs = ((item.runTimeTicks ?? 0) / 10000).round();
    final progressValue = durationMs <= 0
        ? null
        : (positionMs / durationMs).clamp(0.0, 1.0).toDouble();
    return Tappable(
      key: ValueKey('resume-${item.id}'),
      width: width,
      onPress: () => _openResumeDetail(item),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return ClipRRect(
                  borderRadius: .circular(8),
                  child: Stack(
                    children: [
                      imageUrl == null
                          ? _buildEmptyPrefix()
                          : NetworkImageWidget(
                              url: imageUrl,
                              headers: streamMediaExplorerService.headers,
                              width: constraints.maxWidth,
                              height: constraints.maxHeight,
                              fit: .contain,
                              errorWidget: _buildEmptyPrefix(),
                            ),
                      if (progressValue != null)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: FDeterminateProgress(
                            value: progressValue,
                            style: .delta(
                              motion: .delta(duration: Duration.zero),
                              trackDecoration: .boxDelta(
                                color: Colors.transparent,
                              ),
                              constraints: .tightFor(height: 4),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const .fromLTRB(2, 4, 2, 2),
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: context.theme.typography.body.sm.copyWith(height: 1.2),
                ),
                const SizedBox(height: 4),
                SmartEllipsisText(
                  subtitle,
                  maxLines: 1,
                  preserveLast: 6,
                  style: subtitleStyle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContinueSection() {
    if (_resumeItems.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final itemWidth = 150.0 + (screenWidth - 300).clamp(0, 300) * 0.3;
        return SizedBox(
          height: itemWidth / 16 * 9 + 45,
          child: _HorizontalWheelScroll(
            controller: _resumeScrollController,
            child: ListView.builder(
              controller: _resumeScrollController,
              scrollDirection: Axis.horizontal,
              itemCount: _resumeItems.length,
              itemBuilder: (context, index) {
                return _buildContinuePlaybackCard(
                  _resumeItems[index],
                  itemWidth,
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildGridSection() {
    return SliverSafeArea(
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.crossAxisExtent;
          const itemSpacing = 8.0;
          final minItemWidth = 100.0 + (screenWidth - 300).clamp(0, 500) * 0.15;
          final crossAxisCount = (screenWidth / (minItemWidth + itemSpacing))
              .floor()
              .clamp(2, 100);
          final itemWidth =
              (screenWidth - itemSpacing * (crossAxisCount + 1)) /
              crossAxisCount;
          final imageHeight = itemWidth / 0.7;
          const textHeight = 32;
          final totalHeight = imageHeight + textHeight;
          return SignalBuilder(
            builder: (context) {
              return streamMediaExplorerService.items.value.map(
                data: (items) {
                  return SliverMainAxisGroup(
                    slivers: [
                      SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          childAspectRatio: itemWidth / totalHeight,
                        ),
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final card = _buildMediaCard(items[index]);
                          return index < crossAxisCount
                              ? _focusLibraryOn(.arrowUp, card)
                              : card;
                        }, childCount: items.length),
                      ),
                      if (items.length >= 300)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: .all(16),
                            child: Text(
                              '最多显示300个结果，更多结果请使用筛选',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
                error: (error, stack) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('加载失败\n${error.toString()}')),
                ),
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildBody() {
    if (storage == null) {
      return _error == null
          ? const SizedBox.shrink()
          : Center(child: Text(_error!));
    }
    if (_error != null) {
      return Center(child: Text(_error!));
    }
    return SafeArea(
      bottom: false,
      minimum: const .symmetric(horizontal: 8),
      child: RefreshIndicator(
        onRefresh: _refreshPage,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _focusLibraryOn(
                .arrowDown,
                DpadRegion(
                  horizontalEdge: .stop,
                  child: _buildContinueSection(),
                ),
              ),
            ),
            SliverToBoxAdapter(child: _buildLibrarySection()),
            _buildGridSection(),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SysAppBar(
        title: storage?.name ?? '',
        actions: [
          SignalBuilder(
            builder: (context) {
              final isFiltered = streamMediaExplorerService.filter.value
                  .isFiltered();
              return FButton.icon(
                variant: .ghost,
                onPress: () => _openFilterSheet(),
                child: Icon(
                  FLucideIcons.listFilter,
                  size: 24,
                  color: isFiltered ? context.theme.colors.primary : null,
                ),
              );
            },
          ),
        ],
      ),
      body: DpadRegion(horizontalEdge: .stop, child: _buildBody()),
    );
  }
}

class _HorizontalWheelScroll extends StatelessWidget {
  final ScrollController controller;
  final Widget child;

  const _HorizontalWheelScroll({required this.controller, required this.child});

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: (event) {
        if (event is! PointerScrollEvent || !controller.hasClients) return;
        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
          final delta = event.scrollDelta.dx == 0
              ? event.scrollDelta.dy
              : event.scrollDelta.dx;
          final nextOffset = (controller.offset + delta).clamp(
            controller.position.minScrollExtent,
            controller.position.maxScrollExtent,
          );
          if (nextOffset != controller.offset) {
            controller.jumpTo(nextOffset);
          }
        });
      },
      child: child,
    );
  }
}
