# GZ Loader — iOS 假 QQ 测试机

一个极简 iOS App，用来验证 **游戏会不会把 QQ 登录请求交给一个"假 QQ"**。

不联网、不上号、不碰卡密服务器。只做三件事：

1. 注册 QQ 的一堆 URL Scheme，看游戏会不会调你
2. 把你手里的 acc 拼成 pasteboard，回调游戏
3. 反解任意 pasteboard，对比真 QQ 的包

---

## 怎么拿到 IPA

这台机器上没有 Xcode，所以用 GitHub Actions 免费编译。

```
1. 注册/登录 GitHub
2. New repository → 名字随便，选 Private 也行
3. 把本目录全部文件上传（Add file → Upload files，把整个文件夹拖进去）
4. 点上方 Actions 标签 → 左边选 "Build IPA" → 右边 Run workflow
5. 等 2~3 分钟，进去点 Artifacts → 下载 GZLoader-ipa.zip
6. 解压得到 GZLoader.ipa
```

TrollStore 直接装。

---

## 装上去先干什么（按顺序）

### 第一步：看游戏会不会把请求交给假 QQ

```
1. 把设备上的真 QQ 卸载掉
2. TrollStore 装 GZLoader.ipa
3. 打开游戏 → 点「QQ 登录」
4. 看两件事：
   ├─ GZLoader 有没有被拉起来？
   └─ 日志里 from = 什么？
```

结果对照：

| 现象 | 含义 | 下一步 |
|---|---|---|
| 被拉起，`from` 是游戏的 bundle id | 游戏直接调你了 | 进第二步 |
| 被拉起，`from` 是 `com.apple.mobilesafari` | 游戏走了网页兜底 | 这条路不通 |
| 没被拉起，游戏提示"未安装QQ" | 游戏查了 `LSApplicationProxy` | 把 Info.plist 的 `CFBundleIdentifier` 改成 `com.tencent.mqq` |

### 第二步：反解真 QQ 的包（这一步最值钱）

```
1. 装回真 QQ，正常登录一次游戏
2. 抓那个回调 URL（Surge / Charles / 或任何能看 URL 的工具）
   形如：tencent1106467070://qzapp/mqzone/0?objectlocation=url&pasteboard=<base64>
3. 整段粘进 GZLoader 的输入框
4. 点「解析URL」
5. 看 @354 / @460 / @513 / @548 / @584 五个槽位
```

**这一步直接回答了一个悬了很久的问题：真 QQ 的 `encrytoken`、`pfkey` 到底是固定的还是每次变的。**

- 如果 `@354` 也是 `dd02c11302e09f85400b834bbd3ac04d` → 模板里的值就是对的，不用动
- 如果每次不同 → 说明你现在写死的那两个字段是错的，必须动态取

### 第三步：试上号

```
1. 输入框粘：access_token=xxx&openid=xxx&pay_token=xxx
   或 OP 格式：openid|access_token|pay_token
2. 点「上号」
3. 看日志：pasteboard 生成成功 → 回调游戏 → 游戏是否登录
```

---

## 已知限制

- **需要 game 主动调 `mqqopensdkapi*`**。如果游戏用的是别的 scheme，需要在 Info.plist 的 `CFBundleURLSchemes` 里补上，然后重新编译。
- **真 QQ 必须卸载**，同 scheme 会冲突（iOS 只会给一个 App）。
- 这个版本**不请求任何服务器**，卡密 `GZ-XXXX` 那种格式现在解析不了，只能粘完整 acc。
- 编译用 `swiftc` 直接出二进制，不用 xcodeproj，所以没有 Xcode 也能编。

---

## 目录

```
Sources/main.swift         UIApplicationMain 入口
Sources/AppDelegate.swift  URL 接收 + 请求解析
Sources/KeyVC.swift        界面 + 上号 + 反解
Sources/Pasteboard.swift   867 字节模板 + 五个槽位写入/读取
Sources/Acc.swift          acc / OP 格式解析
Info.plist                 URL Schemes 注册
.github/workflows/build.yml 在线编译
```
