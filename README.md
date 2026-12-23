# 空壳 ParkShell

iOS 空壳聚合 App：框架形态参考 i短剧（空壳、不内置源、板块随源出现），源插件兼容
HentaiPark 源 API 与 i短剧 idj1 协议。**只保留本子/漫画与里番/JAV/视频两类**，
其余分类导入时直接拒绝。

- App 名：空壳（ParkShell）
- Bundle ID：`com.leo.kongke`
- 最低系统：iOS 16
- 技术栈：SwiftUI + 系统 JavaScriptCore（无第三方依赖，保证可编译）

## 功能（P0 骨架）

- 首次启动 18+ 年龄确认；应用锁占位（按钮解锁，待接 Face ID）
- 首页空状态；装了漫画源出现「漫画」板块、装了视频源出现「视频」板块
- 源导入：粘贴代码 / 文件 / URL；支持 Park.register 源、.idjplugin 插件包、idj1 裸 JS（手动填 manifest）
- 类型硬过滤：idj1 只接受 `comic/video/shortdrama`；Park 只接受 `comic+doujin`、`video+anime/jav/adult`
- JS 沙箱：每次调用隔离上下文，唯一联网通道 `host.http`，域名白名单校验（含 IP:端口媒体主机）
- 列表 / 板块切换 / 搜索 / 详情 / 章节
- 漫画阅读器：条漫滚动 + 分页两种模式，进度保存
- 视频播放器：AVPlayer 播 HLS/MP4，支持自定义请求头（Referer/Cookie），多线路切换
- 收藏 / 历史 / 进度本地 JSON 存储；模糊封面、无痕模式开关；源管理（启停/删除）

已知限制：HTML 解析为极简实现（复杂源可能不兼容）；封面图不带自定义请求头；
无 MPV 内核、无下载、无订阅、无源仓库。见设计方案的 P1–P5 路线图。

## 本地 Mac 构建

```bash
brew install xcodegen
xcodegen generate
open ParkShell.xcodeproj
```

在 Xcode 里选择自己的签名团队后真机运行，或命令行打包未签名 IPA：

```bash
xcodebuild -project ParkShell.xcodeproj -scheme ParkShell \
  -configuration Release -sdk iphoneos -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO build
mkdir -p Payload
cp -R build/Build/Products/Release-iphoneos/ParkShell.app Payload/
zip -r ParkShell-unsigned.ipa Payload
```

## GitHub Actions 云端构建

把本目录推到 GitHub 仓库后，在 Actions 页手动运行 **Build unsigned IPA**
（或推送到 main 自动触发）。构建在 macos runner 上用 XcodeGen 生成工程、
xcodebuild 打未签名包，产物 `ParkShell-unsigned.ipa` 在运行记录的 Artifacts 里下载。

## 侧载安装

未签名 IPA 不能直接安装，需签名后侧载，任选其一：

- **TrollStore**（支持的系统版本）：直接用 TrollStore 打开 IPA 安装
- **自签工具**：AltStore / SideStore / Sideloadly，用自己的 Apple ID 签名安装（免费账号 7 天有效期）
- **付费开发者账号**：在 Xcode 里配置签名后 Archive 分发

## 验证状态

⚠️ 本工程在 Linux 环境编写，**未在本机编译验证**（无 Xcode）。
JS 适配层（双协议归一化、host.http Promise 桥）已用 Node 实测通过；
Swift 代码按 iOS 16 API 保守编写，首次云端构建如有编译错误，按日志修复即可。
