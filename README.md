# fldanplay

![GitHub Release](https://img.shields.io/github/v/release/huangshi10492/flutter_danmaku_player)

fldanplay 是一款跨平台的本地/网络媒体播放应用，支持弹幕显示。

## 支持平台
- Android
- Windows
- Linux
- Android TV（可在设置中开启dpad功能）

待支持：macOS、iOS（目前缺少设备适配）。

## 功能
- **视频播放**（基于[Predidit/media-kit](https://github.com/Predidit/media-kit)）
  - Anime4K超分辨率
  - 自定义字幕字体、大小和位置
  - TV版播放界面
  - 外部字幕导入
  - 双字幕
- **弹幕显示**
  - 外观配置
  - 自定义弹幕源
  - 分源设置延迟
  - 自动匹配
  - 接入[弹弹play开放平台](https://www.dandanplay.com)
- **媒体源**
  - 本地文件夹
  - WebDAV
  - Jellyfin/Emby（支持转码）
  - FTP
  - SMB
  - 飞牛影视（基础支持）
- **历史记录**
  - WebDAV同步
- **其他**
  - 完善的焦点系统
  - 离线缓存
  - 外部打开方式
  - 更多功能持续开发中……

## 贡献
欢迎任何形式的贡献，包括但不限于代码提交、问题反馈等。

## 鸣谢
- [弹弹play开放平台](https://www.dandanplay.com)
- [media-kit/media-kit](https://github.com/media-kit/media-kit)
- [Predidit/media-kit](https://github.com/Predidit/media-kit)
- [duobaseio/forui](https://github.com/duobaseio/forui)
- [Predidit/Kazumi](https://github.com/Predidit/Kazumi)
- [ales-drnz/libmpv-scripts](https://github.com/ales-drnz/libmpv-scripts): libsmb2编译参考