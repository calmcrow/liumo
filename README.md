<div align="center">

# 劉墨

> 留下墨迹，传承千年。
> 一笔一墨，皆有传承。

**A local-first Chinese calligraphy rubbings client built with Flutter.**

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/calmcrow/liumo?include_prereleases&logo=github)](https://github.com/calmcrow/liumo/releases)
[![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20Android-lightgrey)](#-平台支持)
[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![CI](https://github.com/calmcrow/liumo/actions/workflows/ci.yml/badge.svg)](https://github.com/calmcrow/liumo/actions/workflows/ci.yml)

古人的笔墨留在碑帖之中，今人的笔墨留在纸上。
以墨为媒，连接古今——让每一笔都有来处，让每一字都有回响。

---

## ⚠️ 使用声明（务必阅读）

**本项目仅供学习与研究使用。**

- 本项目的数据来源于对某公开应用的**公开接口**进行的逆向分析，**仅供技术学习与研究**；
- 本项目**不存储、不传播**任何碑帖图片、视频等内容资源，所有内容均来自公开网络，版权归原权利人所有；
- 本项目**不含**账号系统、会员支付、内容上传等功能，不与任何商业服务对接；
- 如果你持有本项目的源码或二进制，请在 **24 小时内**用于学习后自行删除，不得用于任何商业用途或长期保存；
- 如你是相关权利人且认为本项目侵犯了你的权益，请提交 issue，我们会在确认后第一时间下架。

**下载即表示你已阅读并同意以上声明。**

</div>

---

## ✨ 功能

### 🖼 碑帖长卷
整帖多页连成横向长卷，从右向左连续观看，支持捏合缩放、逐页懒加载（大帖不占内存）。上次浏览位置自动记忆。

### 🔍 单字检索
单帖内按 **部首 / 结构 / 拼音 / 笔画序** 浏览全部单字，支持帖内搜索。每个字可进入大字页查看高清图。

### 📖 释文对照
整帖页图上逐字叠加印刷体对照（可开关）；带字坐标的帖支持点击任意字直达其大字页。

### 🎬 示范视频
入驻书法名家的单字书写示范，首页视频区直达；桌面端通过本地回环中转在浏览器播放，不暴露源站地址。

### 🖌 印谱
36 部古印谱（飞鸿堂、学山堂、赖古堂……），卷目录 + 卷页滑动浏览。

### ⭐ 收藏与历史
碑帖、单字均可收藏；最近浏览自动记录，全部数据保存在本地，**无账号、无社交、无付费**。

## 📸 界面

| 碑帖长卷 | 大字页 | 字典 |
|---|---|---|
| 长卷滑动 + 释文对照 | 大字 + 辅助线 + 同帖单字条 | 按部首/结构检索 |

（截图待补）

## 📦 平台支持

| 平台 | 状态 | 产物 |
|------|------|------|
| Linux (x64) | ✅ 完整支持 | `build/linux/x64/release/bundle/` |
| Android | ✅ 完整支持 | `build/app/outputs/flutter-apk/app-release.apk` |
| Windows / macOS / iOS | 🚧 未配置 | — |

## 🚀 快速开始

### 环境要求

- Flutter 3.50+ / Dart 3.14+（含对应平台工具链）
- Linux 桌面：GTK 3 开发头文件、clang/cmake/ninja
- Android：NDK（r28+）、CMake 3.22+
- C++ 编译器需支持 **C++20**（GCC 10+ / Clang 10+）

### 构建

```bash
# 1. 编写私有配置 native/zsbtapi/secrets.json（见下文「配置文件」）
flutter pub get

# 2. 生成混淆配置头
./native/zsbtapi/build.sh

# 3. Linux
flutter build linux --release
./build/linux/x64/release/bundle/zsbt_local

# 4. Android
flutter build apk --release
```

Android release 必须使用本机 `android/key.properties` 配置独立签名；缺少该文件、缺少必填项或 keystore 路径不存在时构建会直接失败，不会回退到 debug 签名。详见 [电脑端编译说明](电脑端编译说明.md)。

### 配置文件

`native/zsbtapi/secrets.json` 存放数据源地址与接口路径，**不属于本项目发布物**（内容为第三方服务的地址信息，本项目作者不持有其版权）。构建前需自行提供：

```json
{
  "BASE_URL": "…", "CDN": "…", "SIGN_SECRET": "…",
  "EP_*": "…"
}
```

完整键列表见 `gen_secrets.py` 开头的校验数组；文件缺失或键不全时构建会直接报错提示。

缺失该文件时构建会给出明确报错。配置在编译期经 XOR 混淆写入二进制，仓库中不包含私有构建输入；客户端二进制仍可被静态分析，因此这种混淆不能保护密钥或访问凭证。

## 🏗 架构

```
lib/
├── core/               # 基础设施
│   ├── api_client.dart     # HTTP 客户端（重试/解包/图片URL编码）
│   ├── remote_api.dart     # 端点门面：所有外部访问的唯一入口
│   ├── native_config.dart  # FFI 绑定：从混淆配置读取端点
│   ├── api_ids.dart        # 配置项数字 id（生成物）
│   ├── video_relay.dart    # 桌面视频本地回环中转
│   ├── app_state.dart      # 全局状态（tab/收藏）
│   └── theme.dart          # 视觉主题（宣纸米色/朱砂红）
├── data/
│   ├── repository.dart     # 数据仓库：接口→模型，进程内缓存
│   ├── local_store.dart    # 本地持久化（收藏/历史/浏览位置）
│   └── static_data.dart    # 静态枚举
├── models/             # 数据模型（兼容多接口字段别名）
├── widgets/            # 通用组件（异步视图/图片加载/筛选 chips）
└── pages/              # 页面（20+，按功能命名；legacy/ 为停用代码）
native/zsbtapi/         # C++20 配置混淆层（编进主程序）
电脑端编译说明.md        # 工具链、构建、签名与隐私说明
ISSUES.md               # 已知问题与构建工程修复记录
```

### 设计要点

- **配置基础混淆**：host / 接口路径在构建期经 XOR 混淆编入二进制，减少明文字符串扫描命中；这不是加密或秘密保护，客户端配置可被静态分析还原。不要在其中放置个人凭证或高价值密钥
- **有什么放什么**：所有功能入口按服务端数据可用性动态显隐（缺数据的帖不渲染对应按钮）
- **懒加载长卷**：仅构建可视区附近页，fd 与内存占用与帖的页数无关
- **进程内缓存**：页图 / 字列表 / 坐标 / 封面在会话内只拉取一次
- **自动内存管理**：native 层无手动分配，解密结果持有于进程级槽位

## 🛡 隐私与合规

- **无任何遥测**：不收集、不上传、无统计 SDK
- **数据本地保存**：收藏与历史仅存于设备
- **内容版权**：碑帖图片与视频来自公开网络，版权归原权利人，本项目不随包分发
- **签名常量来源**：公共参数算法来自对目标应用 5.0.0 业务字节码的静态还原；本项目不实现账号、会员或支付逻辑

## 📄 许可

[GPL-3.0](LICENSE) © 2026 劉墨 contributors

发布二进制时请同时提供对应源码（含 `native/zsbtapi/`；`secrets.json` 为使用者的私有构建输入，不属于源码义务范围）。

## 🤝 参与

1. Fork → 分支 → 修改（保持 `flutter analyze lib` 0 errors / 0 warnings）
2. 新功能请先在 issue 讨论
3. 提交前运行 `dart format --output=none --set-exit-if-changed .`、`flutter analyze` 和 `flutter test`，并阅读 [已知问题](ISSUES.md)
