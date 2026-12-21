# 已知问题（Issues）

本文件记录当前版本已确认但尚未修复的问题，供后续维护者参考。

## 视频播放器

### 播放结束后按钮状态未复位

- **现象**：移动端视频播放完成后，播放器上的按钮仍显示“播放”（`Icons.play_arrow`）状态，而不是预期的“暂停/重新播放”状态；用户看到的界面状态与实际播放状态不一致。
- **相关代码**：`lib/pages/video_player_page.dart` 中的 `_mobileView`，播放按钮图标由 `controller.value.isPlaying` 决定。
- **可能原因**：视频播放到结尾后 `isPlaying` 虽变为 `false`，但未监听 `controller` 的完成事件做显式状态刷新，或结束态未与按钮的显示语义（播放/重新播放）对齐。
- **状态**：已修复。控制器增加状态监听，结束或暂停后立即刷新按钮；重载时先释放旧控制器，避免后台继续播放。

## 构建工程修复记录

以下问题已修复，并通过本机 Flutter 3.50.3 的依赖解析和可用验证：

- **Gradle wrapper 可跟踪**：`android/.gitignore` 不再忽略 wrapper 脚本和 JAR。
- **禁止 debug 签名发布**：release 要求完整且有效的本机 `android/key.properties`，缺失或无效时直接失败。
- **Linux 标识与桌面条目**：应用 ID 已统一为 `io.github.calmcrow.liumo`，bundle 安装时包含 desktop 文件。
- **原生配置生成可重复**：Android CMake 模板纳入版本控制，每次运行 `build.sh` 均同步；生成 ID 使用固定键顺序，输出文件原子替换。
- **依赖与质量检查**：CI 检查格式、静态分析、测试及锁文件漂移；`pubspec.lock` 需与清单同步更新。
