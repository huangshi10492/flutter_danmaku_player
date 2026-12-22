import 'package:fldanplay/model/player.dart';
import 'package:fldanplay/model/video_info.dart';
import 'package:fldanplay/page/player/player_common.dart';
import 'package:fldanplay/page/player/right_drawer/danmaku_info.dart';
import 'package:fldanplay/page/player/right_drawer/danmaku_filter.dart';
import 'package:fldanplay/page/player/right_drawer/episode_list.dart';
import 'package:fldanplay/page/player/right_drawer/track_page.dart';
import 'package:fldanplay/page/player/right_drawer/danmaku_search_page.dart';
import 'package:fldanplay/page/player/right_drawer/danmaku_settings.dart';
import 'package:fldanplay/service/configure.dart';
import 'package:fldanplay/service/global.dart';
import 'package:fldanplay/service/player/player.dart';
import 'package:fldanplay/service/stream_media_explorer.dart';
import 'package:fldanplay/utils/icon.dart';
import 'package:fldanplay/utils/theme.dart';
import 'package:fldanplay/utils/utils.dart';
import 'package:fldanplay/widget/danmaku_keyword_filter.dart';
import 'package:fldanplay/widget/directional_scroll_view.dart';
import 'package:fldanplay/widget/settings/radio_settings_section.dart';
import 'package:fldanplay/widget/settings/settings_section.dart';
import 'package:fldanplay/widget/settings/settings_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forui/forui.dart';
import 'package:get_it/get_it.dart';
import 'package:signals_flutter/signals_flutter.dart';

enum RightDrawerType {
  moreActions,
  danmakuInfo,
  danmakuSearch,
  danmakuSettings,
  danmakuFilter,
  episode,
  speed,
  streamQuality,
  audioTrack,
  subtitleTrack,
  metadata,
  playerUI,
  danmakuKeywordFilter,
  superResolution,
}

class RightDrawerContent extends StatelessWidget {
  RightDrawerContent({
    super.key,
    required this.drawerType,
    required this.playerService,
    required this.onEpisodeSelected,
    required this.onDrawerChanged,
    required this.videoInfo,
  });

  final RightDrawerType drawerType;
  final VideoPlayerService playerService;
  final void Function(int index) onEpisodeSelected;
  final void Function(RightDrawerType newType) onDrawerChanged;
  final VideoInfo videoInfo;
  final _globalService = GetIt.I.get<GlobalService>();

  @override
  Widget build(BuildContext context) {
    return PlayerSidePanel(child: Scaffold(body: _buildContent(context)));
  }

  Widget _buildContent(BuildContext context) {
    switch (drawerType) {
      case RightDrawerType.speed:
        return _buildSpeedSettings(context);
      case RightDrawerType.streamQuality:
        return _buildStreamQualitySettings(context);
      case RightDrawerType.moreActions:
        return _buildMoreActions(context);
      case RightDrawerType.danmakuInfo:
        return DanmakuInfoPanel(
          danmakuService: playerService.danmakuService,
          playerService: playerService,
          onDrawerChanged: onDrawerChanged,
        );
      case RightDrawerType.danmakuSearch:
        return _buildDanmakuSearch(context);
      case RightDrawerType.danmakuSettings:
        return DanmakuSettingsPanel(
          danmakuService: playerService.danmakuService,
        );
      case RightDrawerType.danmakuFilter:
        return DanmakuFilterPanel(
          danmakuService: playerService.danmakuService,
          onDrawerChanged: onDrawerChanged,
        );
      case RightDrawerType.episode:
        return EpisodeListPanel(
          playerService: playerService,
          onEpisodeSelected: onEpisodeSelected,
          videoInfo: videoInfo,
        );
      case RightDrawerType.audioTrack:
        return AudioTrackPage(
          playerService: playerService,
          onStreamReload: () => onEpisodeSelected(videoInfo.videoIndex),
        );
      case RightDrawerType.subtitleTrack:
        return SubtitleTrackPage(
          playerService: playerService,
          onStreamReload: () => onEpisodeSelected(videoInfo.videoIndex),
        );
      case RightDrawerType.metadata:
        return _buildMetadataPanel(context);
      case RightDrawerType.playerUI:
        return _buildPlayerUI(context);
      case .danmakuKeywordFilter:
        return DanmakuKeywordFilter();
      case .superResolution:
        return _buildSuperResolution(context);
    }
  }

  Widget _buildSpeedSettings(BuildContext context) {
    return SingleChildScrollView(
      child: SignalBuilder(
        builder: (context) {
          final speed = playerService.playbackSpeed.value;
          final configure = GetIt.I.get<ConfigureService>();
          final doubleSpeed = configure.doublePlaySpeed.value;
          return SettingsSection(
            children: [
              SettingsTile.sliderTile(
                title: '当前播放速度',
                details: '${speed.toStringAsFixed(2)}X',
                silderValue: Utils.speedToSlider(speed),
                silderMin: 1,
                silderMax: 28,
                silderDivisions: 27,
                onSilderChange: (value) {
                  playerService.setPlaybackSpeed(Utils.sliderToSpeed(value));
                },
              ),
              SettingsTile.sliderTile(
                title: '长按加速播放速度',
                details: '${doubleSpeed.toStringAsFixed(2)}X',
                silderValue: doubleSpeed,
                silderMin: 1,
                silderMax: 8,
                silderDivisions: 28,
                onSilderChange: (value) {
                  configure.doublePlaySpeed.value = value;
                },
              ),
              SettingsTile.switchTile(
                title: '跟随当前速度加速',
                onBoolChange: (value) {
                  configure.doubleWithNowSpeed.value = value;
                },
                switchValue: configure.doubleWithNowSpeed.value,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStreamQualitySettings(BuildContext context) {
    final explorer = GetIt.I.get<StreamMediaExplorerService>();
    final configure = GetIt.I.get<ConfigureService>();
    var pendingBitrate = explorer.tranOpt.bitrate;
    var pendingEmbedSubtitle = configure.transEmbedSub.value;
    return StatefulBuilder(
      builder: (context, setState) {
        return ListView(
          children: [
            SettingsSectionTitle('码率'),
            RadioSettingsSection(
              showOnlySubtitle: true,
              options: explorer.tranOpt.generateBitrateMap(),
              value: pendingBitrate.toString(),
              onChange: (value) {
                setState(() => pendingBitrate = int.parse(value));
              },
            ),
            SettingsSectionTitle('字幕加载方式'),
            RadioSettingsSection(
              showOnlySubtitle: true,
              options: const {'false': '外部字幕（客户端加载）', 'true': '内嵌字幕（服务端烧录）'},
              value: pendingEmbedSubtitle.toString(),
              onChange: (value) {
                setState(() => pendingEmbedSubtitle = value == 'true');
              },
            ),
            Padding(
              padding: const .symmetric(vertical: 16),
              child: FButton(
                onPress: () async {
                  if (context.mounted) Navigator.pop(context);
                  final changed =
                      pendingBitrate != explorer.tranOpt.bitrate ||
                      pendingEmbedSubtitle != configure.transEmbedSub.value;
                  explorer.tranOpt.bitrate = pendingBitrate;
                  configure.transEmbedSub.value = pendingEmbedSubtitle;
                  if (changed) onEpisodeSelected(videoInfo.videoIndex);
                },
                child: const Text('确定'),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMoreActions(BuildContext context) {
    final configure = GetIt.I.get<ConfigureService>();
    return SingleChildScrollView(
      child: FItemGroup(
        style: settingsItemGroupStyle,
        children: [
          if (configure.danmakuServiceEnable.value) ...[
            FItem(
              prefix: const Icon(MyIcon.danmaku, size: 20),
              title: Text('弹幕信息'),
              onPress: () => onDrawerChanged(.danmakuInfo),
            ),
            FItem(
              prefix: const Icon(FLucideIcons.palette, size: 20),
              title: Text('弹幕外观'),
              onPress: () => onDrawerChanged(.danmakuSettings),
            ),
            FItem(
              prefix: const Icon(FLucideIcons.funnel, size: 20),
              title: Text('弹幕过滤与延迟'),
              onPress: () => onDrawerChanged(.danmakuFilter),
            ),
          ],
          FItem(
            prefix: const Icon(Icons.audiotrack_outlined, size: 20),
            title: Text('音频选择'),
            onPress: () => onDrawerChanged(.audioTrack),
          ),
          FItem(
            prefix: const Icon(FLucideIcons.closedCaption, size: 20),
            title: Text('字幕选择'),
            onPress: () => onDrawerChanged(.subtitleTrack),
          ),
          FItem(
            prefix: const Icon(FLucideIcons.wrench, size: 20),
            title: Text('播放器显示设置'),
            onPress: () => onDrawerChanged(.playerUI),
          ),
          if (playerService.canChangeStreamQuality)
            FItem(
              prefix: const Icon(FLucideIcons.gauge, size: 20),
              title: const Text('码率设置'),
              onPress: () => onDrawerChanged(.streamQuality),
            ),
          FItem(
            prefix: const Icon(FLucideIcons.hd, size: 20),
            title: Text('超分辨率'),
            onPress: () => onDrawerChanged(.superResolution),
          ),
          FItem(
            prefix: const Icon(FLucideIcons.info, size: 20),
            title: Text('播放信息'),
            onPress: () => onDrawerChanged(.metadata),
          ),
        ],
      ),
    );
  }

  Widget _buildDanmakuSearch(BuildContext context) {
    return DanmakuSearchPage(
      searchEpisodes: (name, url) async {
        return playerService.danmakuService.searchEpisodes(name, url);
      },
      onEpisodeSelected: (episode) {
        Navigator.pop(context); // 关闭 sheet
        _globalService.showNotification('正在加载指定弹幕...');
        playerService.danmakuService.selectEpisodeAndLoadDanmaku(
          videoInfo.uniqueKey,
          episode,
        );
      },
    );
  }

  Widget _buildMetadataPanel(BuildContext context) {
    return FutureBuilder(
      future: playerService.getMetadata(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('加载失败'));
        }
        final data = snapshot.data!;
        final style = context.theme.typography.body.xl;
        final map = <(String, String)>[
          ('视频来源', data.media),
          ('硬件解码器', data.hwdec),
          ('视频输出', data.videoOutput),
          ('视频信息', data.videoParams),
          ('音频信息', data.audioParams),
        ];
        return DirectionalScrollView(
          child: Column(
            crossAxisAlignment: .stretch,
            children: List.generate(map.length, (index) {
              final (label, value) = map[index];
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index < map.length - 1 ? 16 : 0,
                ),
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(label, style: style),
                    const SizedBox(height: 8),
                    SelectableText(value),
                  ],
                ),
              );
            }),
          ),
        );
      },
    );
  }

  Widget _buildPlayerUI(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final configure = GetIt.I.get<ConfigureService>();
        return ListView(
          children: [
            SettingsSection(
              title: '控制栏显示',
              children: [
                SettingsTile.switchTile(
                  title: '显示章节',
                  switchValue: configure.showChapter.value,
                  onBoolChange: (value) {
                    configure.showChapter.value = value;
                  },
                ),
                SettingsTile.switchTile(
                  title: '显示弹幕趋势',
                  switchValue: configure.showDanmakuTrend.value,
                  onBoolChange: (value) {
                    configure.showDanmakuTrend.value = value;
                  },
                ),
                SettingsTile.switchTile(
                  title: '始终显示进度条',
                  switchValue: configure.alwaysShowProgressBar.value,
                  onBoolChange: (value) {
                    configure.alwaysShowProgressBar.value = value;
                  },
                ),
              ],
            ),
            SettingsSectionTitle('下一章节按钮显示模式'),
            RadioSettingsSection(
              showOnlySubtitle: true,
              options: {'0': '优先显示章节跳转', '1': '只显示时间跳转', '2': '同时显示章节和时间跳转'},
              value: configure.jumpButtonMode.value.toString(),
              onChange: (value) {
                configure.jumpButtonMode.value = int.parse(value);
              },
            ),
            SignalBuilder(
              builder: (context) {
                final style = configure.subtitleSettings.value;
                void update(SubtitleStyle next) {
                  configure.subtitleSettings.value = next;
                }

                return SettingsSection(
                  title: '字幕样式',
                  children: [
                    SettingsTile.sliderTile(
                      title: '字体大小',
                      details: style.fontSize.toString(),
                      silderValue: style.fontSize.toDouble(),
                      silderMin: 30,
                      silderMax: 70,
                      silderDivisions: 40,
                      onSilderChange: (value) {
                        update(style.copyWith(fontSize: value.round()));
                      },
                    ),
                    SettingsTile.switchTile(
                      title: '主字幕样式覆盖',
                      switchValue: style.primaryStyleOverride,
                      onBoolChange: (value) {
                        update(style.copyWith(primaryStyleOverride: value));
                      },
                    ),
                    SettingsTile.sliderTile(
                      title: '主字幕缩放',
                      details: style.primarySubScale.toStringAsFixed(2),
                      silderValue: style.primarySubScale,
                      silderMin: 0.5,
                      silderMax: 2.0,
                      silderDivisions: 30,
                      onSilderChange: (value) {
                        update(
                          style.copyWith(
                            primarySubScale: (value * 20).round() / 20,
                          ),
                        );
                      },
                    ),
                    SettingsTile.sliderTile(
                      title: '主字幕位置',
                      details: style.primarySubPos.toString(),
                      silderValue: style.primarySubPos.toDouble(),
                      silderMin: 50,
                      silderMax: 120,
                      silderDivisions: 70,
                      onSilderChange: (value) {
                        update(style.copyWith(primarySubPos: value.round()));
                      },
                    ),
                    SettingsTile.switchTile(
                      title: '次字幕样式覆盖',
                      switchValue: style.secondaryStyleOverride,
                      onBoolChange: (value) {
                        update(style.copyWith(secondaryStyleOverride: value));
                      },
                    ),
                    SettingsTile.sliderTile(
                      title: '次字幕缩放',
                      details: style.secondarySubScale.toStringAsFixed(2),
                      silderValue: style.secondarySubScale,
                      silderMin: 0.5,
                      silderMax: 2.0,
                      silderDivisions: 30,
                      onSilderChange: (value) {
                        update(
                          style.copyWith(
                            secondarySubScale: (value * 20).round() / 20,
                          ),
                        );
                      },
                    ),
                    SettingsTile.sliderTile(
                      title: '次字幕位置',
                      details: style.secondarySubPos.toString(),
                      silderValue: style.secondarySubPos.toDouble(),
                      silderMin: 0,
                      silderMax: 150,
                      silderDivisions: 150,
                      onSilderChange: (value) {
                        update(style.copyWith(secondarySubPos: value.round()));
                      },
                    ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildSuperResolution(BuildContext context) {
    final configure = GetIt.I.get<ConfigureService>();
    final type = Signal(playerService.superResolutionType);
    return ListView(
      children: [
        const SizedBox(height: 4),
        SignalBuilder(
          builder: (context) {
            return RadioSettingsSection(
              showOnlySubtitle: true,
              options: const {
                '0': '关闭',
                '1': 'Mode A (HQ)',
                '2': 'Mode A (Fast)',
                '3': 'Mode B (HQ)',
                '4': 'Mode B (Fast)',
              },
              value: type.value.toString(),
              onChange: (value) {
                type.value = int.parse(value);
              },
            );
          },
        ),
        const SizedBox(height: 8),
        FButton(
          variant: .secondary,
          onPress: () {
            playerService.superResolutionType = type.value;
            playerService.setSuperResolution();
          },
          child: Text('仅本次有效'),
        ),
        const SizedBox(height: 8),
        FButton(
          variant: .secondary,
          onPress: () {
            playerService.superResolutionType = type.value;
            configure.superResolutionType.value = type.value;
            playerService.setSuperResolution();
          },
          child: Text('保存为默认设置'),
        ),
      ],
    );
  }
}
