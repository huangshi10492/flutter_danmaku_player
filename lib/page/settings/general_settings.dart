import 'dart:io';

import 'package:fldanplay/service/configure.dart';
import 'package:fldanplay/theme/colors.dart';
import 'package:fldanplay/theme/widget/adaptive_dialog.dart';
import 'package:fldanplay/widget/scale_app.dart';
import 'package:fldanplay/widget/settings/settings_scaffold.dart';
import 'package:fldanplay/widget/settings/settings_section.dart';
import 'package:fldanplay/widget/settings/settings_tile.dart';
import 'package:fldanplay/widget/tappable.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forui/forui.dart';
import 'package:get_it/get_it.dart';
import 'package:signals_flutter/signals_flutter.dart';

class GeneralSettingsPage extends StatefulWidget {
  const GeneralSettingsPage({super.key});

  @override
  State<GeneralSettingsPage> createState() => _GeneralSettingsPageState();
}

class _GeneralSettingsPageState extends State<GeneralSettingsPage> {
  static const _engineChannel = MethodChannel('fldanplay/engine');
  final _impellerEnable = signal(false);

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) _loadImpellerState();
  }

  Future<void> _loadImpellerState() async {
    final enabled = await _engineChannel.invokeMethod<bool>(
      'isImpellerEnabled',
    );
    if (enabled != null) _impellerEnable.value = enabled;
  }

  Future<void> _setImpellerEnabled(bool enabled) async {
    _impellerEnable.value = enabled;
    await _engineChannel.invokeMethod('setImpellerEnabled', enabled);
  }

  void _showThemeColorDialog(BuildContext context, ConfigureService configure) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showFDialog(
      context: context,
      builder: (context, style, animation) {
        return AdaptiveDialog(
          style: style,
          animation: animation,
          title: const Text('选择主题颜色'),
          body: SingleChildScrollView(
            child: Center(
              child: Wrap(
                alignment: .center,
                children: AppColors.values.map((color) {
                  final isSelected = configure.themeColor.value == color.tag;
                  final themeColor =
                      (isDark ? color.dark : color.light).primary;
                  return Tappable(
                    width: 70,
                    height: 80,
                    isSelected: isSelected,
                    onPress: () {
                      configure.themeColor.value = color.tag;
                    },
                    child: Column(
                      mainAxisAlignment: .center,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: themeColor,
                            shape: .circle,
                          ),
                          child: null,
                        ),
                        const SizedBox(height: 6),
                        Text(color.tag),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          actions: [
            FButton(
              onPress: () => Navigator.pop(context),
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
  }

  void _showUiScaleDialog(BuildContext context, ConfigureService configure) {
    showFDialog(
      context: context,
      builder: (context, style, animation) {
        final uiScale = Signal<double>(configure.uiScale.value);
        return AdaptiveDialog(
          style: style,
          animation: animation,
          title: Text('界面缩放'),
          body: SignalBuilder(
            builder: (context) {
              return Material(
                color: Colors.transparent,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: .start,
                  children: [
                    MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(navigationMode: .directional),
                      child: Slider(
                        value: uiScale.value,
                        min: 0.5,
                        max: 2.0,
                        divisions: 15,
                        label: uiScale.value.toStringAsFixed(1),
                        onChanged: (value) {
                          uiScale.value = value;
                        },
                      ),
                    ),
                    Text('当前缩放：${uiScale.value.toStringAsFixed(1)}'),
                  ],
                ),
              );
            },
          ),
          actions: [
            FButton(
              onPress: () {
                Navigator.pop(context);
                configure.uiScale.value = uiScale.value;
                ScaledWidgetsFlutterBinding.instance.scaleFactor =
                    uiScale.value;
              },
              child: const Text('确定'),
            ),
            FButton(
              variant: .outline,
              onPress: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final configure = GetIt.I<ConfigureService>();
    return SettingsScaffold(
      title: '通用设置',
      child: SignalBuilder(
        builder: (context) {
          return Column(
            children: [
              SettingsSection(
                title: '外观',
                children: [
                  SettingsTile.radioTile(
                    title: '主题模式',
                    radioValue: configure.themeMode.value,
                    onRadioChange: (value) {
                      configure.themeMode.value = value;
                    },
                    radioOptions: {'跟随系统': '0', '浅色模式': '1', '深色模式': '2'},
                  ),
                  SettingsTile.navigationTile(
                    title: '主题颜色',
                    details: configure.themeColor.value,
                    onPress: () => _showThemeColorDialog(context, configure),
                  ),
                  SettingsTile.navigationTile(
                    title: 'ui缩放',
                    details: configure.uiScale.value.toStringAsFixed(1),
                    onPress: () => _showUiScaleDialog(context, configure),
                  ),
                ],
              ),
              SettingsSection(
                title: 'dpad',
                children: [
                  SettingsTile.switchTile(
                    title: '开启dpad',
                    subtitle: '符合TV用户直觉的焦点系统，重启后完整生效',
                    switchValue: configure.dpadEnable.value,
                    onBoolChange: (value) {
                      configure.dpadEnable.value = value;
                    },
                  ),
                ],
              ),
              SizedBox(height: 8),
              FAlert(
                title: Text(
                  '开启dpad将会启用tv版播放界面和焦点高亮显示',
                  style: context.theme.typography.body.xs,
                ),
              ),
              if (Platform.isAndroid) ...[
                SettingsSection(
                  title: '渲染',
                  children: [
                    SettingsTile.switchTile(
                      title: 'Impeller渲染',
                      subtitle: '开启Impeller渲染引擎，修改后需重启',
                      switchValue: _impellerEnable.value,
                      onBoolChange: _setImpellerEnabled,
                    ),
                  ],
                ),
                SizedBox(height: 8),
                FAlert(
                  title: Text(
                    '如果播放时遇到渲染异常无法显示，可尝试关闭Impeller渲染引擎',
                    style: context.theme.typography.body.xs,
                  ),
                ),
              ],
              SettingsSection(
                title: '缓存',
                children: [
                  SettingsTile.switchTile(
                    title: '优先使用离线缓存',
                    subtitle: '开启后，优先使用离线缓存播放视频',
                    switchValue: configure.offlineCacheFirst.value,
                    onBoolChange: (value) {
                      configure.offlineCacheFirst.value = value;
                    },
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
