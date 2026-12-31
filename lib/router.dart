import 'dart:io';

import 'package:auto_orientation_v2/auto_orientation_v2.dart';
import 'package:fldanplay/model/stream_media.dart';
import 'package:fldanplay/model/video_info.dart';
import 'package:fldanplay/page/file_explorer.dart';
import 'package:fldanplay/page/history.dart';
import 'package:fldanplay/page/offline_cache.dart';
import 'package:fldanplay/page/player/player.dart';
import 'package:fldanplay/page/player/tv_player.dart';
import 'package:fldanplay/page/root.dart';
import 'package:fldanplay/page/settings/about_page.dart';
import 'package:fldanplay/page/settings/general_settings.dart';
import 'package:fldanplay/page/settings/danmaku_settings.dart';
import 'package:fldanplay/page/settings/log_page.dart';
import 'package:fldanplay/page/settings/log_view.dart';
import 'package:fldanplay/page/settings/player_settings.dart';
import 'package:fldanplay/page/settings/settings.dart';
import 'package:fldanplay/page/settings/font_manager.dart';
import 'package:fldanplay/page/settings/maintenance_page.dart';
import 'package:fldanplay/page/settings/sync_settings.dart';
import 'package:fldanplay/page/storage_edit.dart';
import 'package:fldanplay/page/stream_media/detail.dart';
import 'package:fldanplay/page/stream_media/explorer.dart';
import 'package:fldanplay/service/configure.dart';
import 'package:fldanplay/utils/theme.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPage;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:forui/forui.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

const String rootPath = '/';
const String storageEditPath = '/storage-edit';
const String fileExplorerPath = '/file-explorer';
const String streamMediaExplorerPath = '/stream-media-explorer';
const String streamMediaDetailPath = '/stream-media-detail';
const String historyPath = '/history';
const String offlineCachePath = '/offline-cache';
const String videoPlayerPath = '/video-player';
const String settingsPath = '/settings';

final rootNavigatorKey = GlobalKey<NavigatorState>();
final router = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: rootPath,
  routes: [
    GoRoute(
      path: rootPath,
      pageBuilder: (context, state) => transitionPage(
        state,
        const RootPage(),
      ),
    ),
    GoRoute(
      path: storageEditPath,
      pageBuilder: (context, state) => transitionPage(
        state,
        StorageEditPage(
          storageKey: state.uri.queryParameters['storage_key'] ?? '',
          storageType: .values.firstWhere(
            (e) => e.name == state.uri.queryParameters['storage_type'],
            orElse: () => .local,
          ),
        ),
      ),
    ),
    GoRoute(
      path: settingsPath,
      pageBuilder: (context, state) => transitionPage(
        state,
        const SettingsPage(),
      ),
      routes: [
        GoRoute(
          path: 'general',
          pageBuilder: (context, state) => transitionPage(
            state,
            const GeneralSettingsPage(),
          ),
        ),
        GoRoute(
          path: 'player',
          pageBuilder: (context, state) => transitionPage(
            state,
            const PlayerSettingsPage(),
          ),
          routes: [
            GoRoute(
              path: 'hardware-decoder',
              pageBuilder: (context, state) => transitionPage(
                state,
                const HardwareDecoderPage(),
              ),
            ),
            GoRoute(
              path: 'video-output',
              pageBuilder: (context, state) => transitionPage(
                state,
                const VideoOutputPage(),
              ),
            ),
            GoRoute(
              path: 'super-resolution',
              pageBuilder: (context, state) => transitionPage(
                state,
                const SuperResolutionPage(),
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'danmaku',
          pageBuilder: (context, state) => transitionPage(
            state,
            const DanmakuSettingsPage(),
          ),
          routes: [
            GoRoute(
              path: 'filter',
              pageBuilder: (context, state) => transitionPage(
                state,
                const DanmakuKeywordFilterPage(),
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'font',
          pageBuilder: (context, state) => transitionPage(
            state,
            const FontManagerPage(),
          ),
        ),
        GoRoute(
          path: 'webdav',
          pageBuilder: (context, state) => transitionPage(
            state,
            const SyncSettingsPage(),
          ),
        ),
        GoRoute(
          path: 'log',
          pageBuilder: (context, state) => transitionPage(
            state,
            const LogPage(),
          ),
          routes: [
            GoRoute(
              path: 'view',
              pageBuilder: (context, state) => transitionPage(
                state,
                LogViewPage(
                  fileName: state.uri.queryParameters['file'] ?? '',
                ),
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'maintenance',
          pageBuilder: (context, state) => transitionPage(
            state,
            const MaintenancePage(),
          ),
        ),
        GoRoute(
          path: 'about',
          pageBuilder: (context, state) => transitionPage(
            state,
            const AboutPage(),
          ),
          routes: [
            GoRoute(
              path: 'update',
              pageBuilder: (context, state) => transitionPage(
                state,
                const UpdateInfoPage(),
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: fileExplorerPath,
      pageBuilder: (context, state) => transitionPage(
        state,
        FileExplorerPage(
          storageKey: state.uri.queryParameters['key'] ?? '',
        ),
      ),
    ),
    GoRoute(
      path: streamMediaExplorerPath,
      pageBuilder: (context, state) => transitionPage(
        state,
        StreamMediaExplorerPage(
          storageKey: state.uri.queryParameters['key'] ?? '',
        ),
      ),
    ),
    GoRoute(
      path: streamMediaDetailPath,
      pageBuilder: (context, state) => transitionPage(
        state,
        StreamMediaDetailPage(
          mediaItem: state.extra as MediaItem,
          enableHero: !(state.uri.queryParameters['enableHero'] == 'false'),
        ),
      ),
    ),
    GoRoute(
      path: historyPath,
      pageBuilder: (context, state) => transitionPage(
        state,
        const HistoryPage(),
      ),
    ),
    GoRoute(
      path: offlineCachePath,
      pageBuilder: (context, state) => transitionPage(
        state,
        const OfflineCachePage(),
      ),
    ),
    GoRoute(
      path: videoPlayerPath,
      pageBuilder: (context, state) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        AutoOrientation.landscapeAutoMode(forceSensor: true);
        final videoInfo = state.extra as VideoInfo;
        final dpad = GetIt.I.get<ConfigureService>().dpadEnable.value;
        final theme = getTheme('neutral', true, touchUI: true);
        return CustomTransitionPage(
          key: state.pageKey,
          child: Theme(
            data: theme.toApproximateMaterialTheme(),
            child: FTheme(
              data: theme,
              child: FAccessibilityScope(
                data: FAccessibility(
                  accessibleNavigation: false,
                  motion: .all,
                  focusHighlight: dpad,
                ),
                child: dpad
                    ? TvVideoPlayerPage(videoInfo)
                    : VideoPlayerPage(videoInfo),
              ),
            ),
          ),
          transitionsBuilder: (_, animation, _, child) {
            return child;
          },
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        );
      },
    ),
  ],
);

/// iOS 使用原生 [CupertinoPage]，保留系统边缘右划返回手势；
/// 其他平台沿用自定义的滑入滑出过渡。
Page<void> transitionPage(GoRouterState state, Widget child) {
  if (Platform.isIOS) {
    return CupertinoPage<void>(key: state.pageKey, child: child);
  }
  return SlideAndExitTransitionPage(key: state.pageKey, child: child);
}

class SlideAndExitTransitionPage extends CustomTransitionPage<void> {
  SlideAndExitTransitionPage({
    required LocalKey super.key,
    required super.child,
  }) : super(
         transitionDuration: const Duration(milliseconds: 400),
         reverseTransitionDuration: const Duration(milliseconds: 400),
         transitionsBuilder: (context, animation, secondaryAnimation, child) {
           final slideFromRight =
               Tween<Offset>(
                 begin: const Offset(1.0, 0.0),
                 end: Offset.zero,
               ).animate(
                 CurvedAnimation(
                   parent: animation,
                   curve: Curves.easeOutCubic,
                   reverseCurve: Curves.easeInCubic,
                 ),
               );
           final slideToLeft =
               Tween<Offset>(
                 begin: Offset.zero,
                 end: const Offset(-0.5, 0.0),
               ).animate(
                 CurvedAnimation(
                   parent: secondaryAnimation,
                   curve: Curves.easeOutCubic,
                   reverseCurve: Curves.easeInCubic,
                 ),
               );
           return SlideTransition(
             position: slideFromRight,
             child: SlideTransition(position: slideToLeft, child: child),
           );
         },
       );
}
