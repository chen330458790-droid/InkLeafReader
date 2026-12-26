# 墨叶阅读（InkLeafReader）— iPhone 纯原生 TXT 小说阅读器

专为 **iPhone（含 iPhone 14 Pro 120Hz 高刷 / 灵动岛 / OLED 纯黑）** 打造的纯原生 **Swift + SwiftUI** 小说阅读器。无需购买苹果电脑，直接通过 **GitHub Actions 云端 macOS** 自动打包出 `.ipa` 安装包。

## ✨ 核心功能

- **纯本地导入 TXT**：支持从「文件」App 批量导入，也支持在微信 / QQ / Safari 里点击 `.txt` 选择「用其他应用打开 → 墨叶阅读」直接入书架。
- **自动防乱码**：内置 UTF-8（含 BOM）、GB18030 / GBK / GB2312、Big5、UTF-16 智能识别，老旧网络小说也能正常显示。
- **自动分章节 + 可重新分章**：
  - 支持标准中文小说（`第一章` / `第102回` / `序章` / `楔子` / `番外` / `尾声` 等）。
  - 支持宽松数字编号、中英文通用、按字数（约 4000 字）自动切分、以及自定义正则表达式。
  - 按字节偏移量分段读取，几十 MB 的超长小说也能秒开不卡顿。
- **双模式翻页**：支持 **左右点击/滑动翻页**（左 28% 上一页、中间呼出菜单、右 28% 下一页）与 **上下连续滚动** 一键切换。
- **护眼与排版**：纸白 / 护眼绿 / 羊皮纸 / **纯黑夜间（OLED 省电）** 4 套主题；字号、行间距、左右边距、系统/宋体/楷体/苹方黑体、屏幕亮度、常亮开关全部可调。
- **目录 / 书签 / 全文搜索**：支持目录正序/倒序切换与筛选、书签收藏与删除、全书关键词搜索（点击直达对应章节）。
- **离线语音听书（支持后台与锁屏控制）**：基于 iOS 系统 `AVSpeechSynthesizer`，支持 0.5x–2.0x 语速、音色选择、15/30/60 分钟或播完本章定时停止，并接入 iPhone 锁屏与灵动岛播放控制。

---

## 🚀 第一步：上传代码到 GitHub（免费）

1. 注册并登录 [GitHub](https://github.com)（免费）。
2. 点击右上角 `+` → `New repository`，创建一个新仓库（例如命名为 `InkLeafReader`，设为 Public 或 Private 都可以）。
3. 把本文件夹 `InkLeafReader` 里的所有文件（**注意包含隐藏的 `.github` 文件夹**）上传到仓库根目录：
   - **方法 A（推荐，命令行）**：在本文件夹打开终端执行：
     ```bash
     git init
     git branch -M main
     git add .
     git commit -m "Initial commit: InkLeafReader"
     git remote add origin https://github.com/你的用户名/InkLeafReader.git
     git push -u origin main
     ```
   - **方法 B（网页上传）**：在仓库页点击 `uploading an existing file`，拖入所有文件后提交。*(如果网页拖入漏掉了 `.github/workflows/build-ipa.yml`，可以在网页点 `Add file → Create new file` 手动补上。)*

---

## ☁️ 第二步：免费云端打包 `.ipa`

1. 代码推送到 GitHub 后，打开你的仓库，点击顶部 **`Actions`** 标签。
2. 你会看到 **`Build iOS IPA`** 工作流正在自动运行（也可以随时点击右侧 **`Run workflow`** 手动触发）。
3. 等待大约 2–4 分钟，变成绿色对勾 ✅ 后点进去。
4. 在页面最下方的 **`Artifacts`** 区域，点击 **`InkLeafReader-iOS-IPA`** 下载压缩包。
5. 解压压缩包，里面就是安装所需的 **`InkLeafReader.ipa`**。

---

## 📱 第三步：用 Windows 电脑装进 iPhone 14 Pro

没有苹果电脑时，推荐使用 **SideStore**（首次连 Windows 电脑安装，以后手机自己连 Wi-Fi 就能续签）或 **AltStore** / **Sideloadly**：

### 推荐：SideStore（装好后平时不用开电脑）
1. 在 Windows 电脑上按 [SideStore 官方教程](https://sidestore.io/) 安装 AltServer / iloader 并把 SideStore 装进你的 iPhone 14 Pro。
2. 在 iPhone 上打开 **「设置 → 隐私与安全性 → 开发者模式」** 并开启（按提示重启手机）。
3. 在 iPhone 上打开 **「设置 → 通用 → VPN 与设备管理」**，信任你的 Apple ID 开发者证书。
4. 把下载好的 `InkLeafReader.ipa` 传到手机「文件」App（微信文件传输助手 / iCloud / 数据线都可以）。
5. 打开 SideStore → 左上角 `+` → 选中 `InkLeafReader.ipa` 安装。
6. 以后每 7 天内，在手机上连着 Wi-Fi 打开 SideStore 点一下 `Refresh All` 就能自己续满 7 天。

### 备选：Sideloadly（最简单快速）
1. Windows 电脑安装 [Sideloadly](https://sideloadly.io/) 和苹果官方 **iTunes**（不要从微软商店装，用官网版）。
2. 数据线连接 iPhone 14 Pro，把 `InkLeafReader.ipa` 拖进 Sideloadly，输入你的 Apple ID，点 `Start` 即可装入。

---

## 💡 使用小技巧

- **提升离线听书音质**：在 iPhone 上打开 **「设置 → 辅助功能 → 朗读内容 → 声音 → 中文」**，免费下载一个 **优化版（Enhanced）或 Siri 语音**，回到墨叶阅读的听书面板切换音色，听感会自然很多。
- **快速体验功能**：刚装好如果手机里暂时没有 `.txt` 小说，点击书架空页面的 **「添加示例短篇体验」** 即可马上测试分章、翻页、搜索与听书。
