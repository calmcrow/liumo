# 仓库优化记录

## 验证环境

- Flutter 3.50.3 stable / Dart 3.14.3（当前官方稳定版）。
- 已通过 `flutter analyze`：0 issues。
- 已通过 `flutter test`：7 项测试全部通过。
- 已通过 Dart 格式检查、`flutter pub get --enforce-lockfile`、`git diff --check`、原生脚本语法检查。
- 本机是 ARM64 Ubuntu 环境，不含 Android SDK/NDK，且没有 `secrets.json` 和发布签名，因此未生成或验证 APK、Linux 安装包。CI 提供标准质量检查入口。

## 正确性与生命周期

- 修复 `material_ui` 与项目加载组件同名导致的编译冲突。
- 播放器监听控制器变化，正确刷新暂停、结束和重播按钮；重载先释放旧控制器，退出页面时移除监听并释放资源。
- 修复异步加载弹窗可能误关闭下层页面的问题；补齐 `ProcessException` 导入。
- 收藏 ID 与离线展示信息统一等待持久化，失败时恢复状态并提示，不再出现只写入一半的状态。
- 搜索缓存先展示、单次请求后台刷新；旧搜索和旧输入提示不会覆盖新结果。
- 同字作者筛选保留完整作者列表，切换书体时重置筛选。
- 书家选择状态正常更新，空名称不再触发字符串越界。
- FFI 使用 `package:ffi` 的 UTF-8 转换；生成常量统一为 lowerCamelCase。

## 性能与资源管理

- 碑帖页的接口 Future 在初始化时创建，分类分页结果复用，不再因 build 重复请求。
- 长卷每个布局周期只计算一次可视范围，移除每个页面内部的重复全列表扫描。
- 拼音仅在首次选择拼音排序时加载，避免进入碑帖就逐字发出大量请求。
- 长卷下载按目标尺寸解码、限制约 64MP 画布、设置请求超时，并在成功或失败后统一释放图片、画布、HTTP 客户端和通知器。
- 视频回环服务增加连接/响应头超时、下游断开取消和映射数量上限。

## 工程与规范

- 全仓 Dart 由 Dart 3.14.3 格式化，应用安全自动修复；迁移 Matrix4 弃用 API 和 `withValues`。
- 补齐直接依赖 `ffi`，同步 `pubspec.lock`，保留 Android 旧 SharedPreferences 后端以兼容现有数据。
- Android 保持当前 Flutter 模板标准：AGP 9.3.1、Kotlin 2.4.20、Gradle 9.5.0、Java 17；wrapper 脚本及 JAR 可跟踪，并加入 Gradle 分发包 SHA-256。
- release 必须配置独立 `android/key.properties`，不再静默使用 debug 签名。
- 原生代码从 C++26 降为实际需要的 C++20；生成顺序固定、原子写入、脚本可重复执行，Android CMake 模板纳入版本控制。
- Linux 应用 ID 与 Android 一致，bundle 包含 desktop 文件。
- 新增 GitHub Actions，检查锁文件漂移、格式、静态分析和测试。
- 原压缩包保持不变；本文件记录优化范围及构建限制。
