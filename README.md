# ImageViewer

macOS 原生图像浏览器，使用 Swift + AppKit 开发，界面与功能参照 FastStone Image Viewer 设计。

当前版本：**0.1.0**

## 构建

需要 macOS 12.0+ 与 Xcode 15+（或 macOS Command Line Tools）。

方式一：用 Xcode 打开 `ImageViewer.xcodeproj`，选择签名 Team 后直接运行。

方式二：命令行打包：

```bash
bash Scripts/build_app.sh
# 产物：build/ImageViewer.app
```

方式三：仅做编译检查：

```bash
swift build
```

新增 Swift 源文件后，需先运行 `python3 Scripts/generate_xcodeproj.py` 刷新 Xcode 工程文件。

## 功能

- 文件浏览：文件夹树、缩略图网格、EXIF 属性面板、收藏夹、最近访问
- 看图：缩放、平移、放大镜、选区放大、实际大小/适合窗口、跨文件夹翻页
- 全屏：四边飞出面板（缩略图条、控制条、工具、EXIF）、幻灯片与背景音乐
- 编辑：旋转、翻转、裁剪、批量调整大小、亮度/对比度/饱和度、灰度/怀旧/负片、画板标注
- 管理：复制/移动到文件夹、重命名、移到废纸篓、批量转换/重命名
- 工具：多图比较、RGB 直方图、设为桌面壁纸、设置面板、快捷键体系

## 许可

GPL-3.0，详见 [LICENSE](LICENSE)。
