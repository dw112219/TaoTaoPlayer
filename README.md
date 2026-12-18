# 韬韬播放器（TaoTaoPlayer）

专为 iPhone 打造的本地有声书 / 音频播放器，基于苹果原生 `AVAudioEngine` 音频管线开发，默认原始最高音质输出，无歌词、无音质压缩干扰。

---

## 核心功能

- **后台播放与锁屏控制**：支持熄屏持续后台播放，锁屏界面与耳机线控支持播放/暂停、上下集、进度拖拽。
- **跳过片头 / 片尾（全局一次设置）**：在播放器中设置好跳过片头秒数与片尾秒数后，默认自动应用到每一集。
- **定时关闭**：
  - 时间档位：`10` / `20` / `30` / `60` 分钟倒计时自动停止
  - 集数档位：播完当前 `1` / `2` / `3` 集后自动停止（并自动定位到下一集待播）
- **倍速播放**：`0.5x ~ 2.0x` 无级滑轨（变速不变调）+ 快捷倍速按钮。
- **简易 5 段均衡器（EQ）**：默认「原声直出」（最高原始音质），内置「清晰人声 / 低音增强 / 夜间柔和 / 自定义」及 5 频段滑块。
- **播放顺序与播放列表**：支持顺序播放、列表循环、单曲循环、随机播放；支持自建播放列表、队列拖拽排序、自动断点记忆与自然集数排序（`1, 2, ..., 10` 不乱序）。
- **多种本地导入方式**：
  - 从 iPhone **「文件」App** 多选音频或直接选择**整个文件夹**导入
  - 内置 **Wi-Fi 无线传书**（电脑浏览器拖入整个文件夹即可传进手机）
  - 支持苹果文档共享目录（可通过数据线 / 爱思助手直接拖入文件）

---

## 第一步：在 Windows 上把 `.wma` 批量转为 `.m4a`

推荐采用 **`.m4a`（AAC 编码）**：在 iPhone 上音质保真度高、省电、且进度条/跳过头尾定位非常精准。

如果您电脑上安装有 FFmpeg（或在转换软件如格式工厂/ShanaEncoder 中选择 **AAC / M4A，码率 96k 或 128k，采样率 44100 Hz**），参考批处理命令如下（PowerShell 示例）：

```powershell
# 进入存放 .wma 的文件夹，批量转为同目录的 converted_m4a 文件夹
New-Item -ItemType Directory -Force converted_m4a | Out-Null
Get-ChildItem *.wma | ForEach-Object {
    ffmpeg -i $_.FullName -c:a aac -b:a 128k -ar 44100 -vn ("converted_m4a\" + $_.BaseName + ".m4a")
}
```

---

## 第二步：无需 Mac，用 GitHub Actions 云打包 `.ipa`

1. 登录 [GitHub](https://github.com)，新建一个仓库（公开或私有均可），例如 `TaoTaoPlayer`。
2. 把本目录（`D:\gemini\projects\TaoTaoPlayer`）里的所有文件推送到该仓库的 `main` 分支：
   ```bash
   git init
   git add .
   git commit -m "init TaoTaoPlayer"
   git branch -M main
   git remote add origin https://github.com/你的用户名/TaoTaoPlayer.git
   git push -u origin main
   ```
3. 打开 GitHub 仓库顶部的 **Actions** 标签页，等待 `Build iOS IPA` 工作流跑完（约 2~3 分钟）。
4. 点开成功的那次运行记录，在页面底部 **Artifacts** 处下载 **`TaoTaoPlayer-ipa`**，解压即可得到 **`TaoTaoPlayer.ipa`**。

---

## 第三步：免费安装到 iPhone（推荐 SideStore）

1. **首次安装准备（仅需一次）**：在 Windows 电脑上按 [SideStore 官方指引](https://sidestore.io) 安装好 SideStore 到您的 iPhone。
2. **安装韬韬播放器**：把下载好的 `TaoTaoPlayer.ipa` 传到手机「文件」App 中，打开 SideStore 点左上角 `+` 选择 `TaoTaoPlayer.ipa`，用您的 Apple ID 完成签名安装。
3. **日常 7 天续签（不用开电脑）**：开启手机上的本地 VPN（StosVPN / WireGuard）并连接 Wi-Fi，打开 SideStore 点一下刷新即可延长 7 天有效期（也可配合 iOS 快捷指令设置自动化提醒/刷新）。
4. 若不想配置 SideStore，也可在 Windows 上使用 **Sideloadly** 或 **爱思助手** 直接连接数据线签名安装。
