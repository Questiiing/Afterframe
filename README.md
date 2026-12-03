# 余帧 · Afterframe

一个只做一件事的观影日记：**把看过的电影记下来——什么时候看的、打了几分、写了什么**。

这是 [Tonkatsu Box](https://github.com/hacan359/tonkatsu_box) 的 fork（MIT）。原项目是一个覆盖九类媒体的收藏管理器；余帧把它砍到只留电影和剧集，删掉进度追踪、看板、Tier list、统计图表、多源搜索那一整套，只保留「看完了，记一笔」这条最短路径，再补上豆瓣和 IMDb 评分。

## 安装与配置 TMDB Key

在 [GitHub Releases](https://github.com/Questiiing/Afterframe/releases) 的 Assets 中下载 Android ARM64 公开版 APK。公开版需要配置自己的 TMDB Key，才能联网搜片和查询 TMDB 影片资料。手动建卡和查看已有观影记录可以直接使用。

1. 用电脑浏览器注册并登录 TMDB，打开 [账户设置 → API](https://www.themoviedb.org/settings/api)。
2. 首次使用时，选择申请 API Key，按页面提示选择开发者用途、阅读条款并填写实际使用情况。用途可填写「在余帧中搜索电影、剧集及查看影片资料」。[TMDB 申请说明](https://developer.themoviedb.org/docs/getting-started)
3. 回到 API 设置页，复制标为 **API Key** 的 32 位十六进制字符串。余帧使用 TMDB v3 的 `api_key`，同一页面的 **API Read Access Token** 是另一种凭证。[TMDB 应用认证说明](https://developer.themoviedb.org/docs/authentication-application)
4. 打开余帧，进入底部「设置 → TMDB Key」，粘贴并点「保存」，再回首页搜一部电影验证。保存后立即生效。

## 它做什么

- **添加一部看过的**：搜片名（TMDB 中文）→ 选片 → 选日期、打分、写短评。搜不到可以手动建卡（只填片名和日期），海报和评分以后再补。
- **搜索重试**：电影和剧集一起搜索。超时后点「重新搜索」，或点搜索框右侧的刷新按钮，可以沿用刚才的片名。
- **短评草稿**：点「短评」右侧的放大图标可以展开编辑。看到「草稿已保存」后，退出应用也能在同一部片的录入框或同一条历史记录中续写。日历补录的草稿回到对应日期即可继续。点「保存这次观看」或「保存修改」才会更新观影记录。
- **每次观看都是一条独立记录**：同一部片看两遍 = 一张卡片 + 两条记录，日历上出现两次，统计里算 2 次 / 1 部。
- **首页**：两列海报卡片，每页 10 张，可按最近看完、我的评分、豆瓣或片名排序。搜索框可按片名、导演或主演查找已看记录，点人物可查看已看作品。新增影片从右上角「＋」进入。
- **分类**：在影片详情的「编辑分类」设置主要和次要类型。首页点「筛选」打开底部面板，可选择「满足任一标签」或「满足全部标签」。搜索、分类和排序可一起使用。
- **日历**：格子直接放海报缩略图，一天多部就是几条色带，角标 ×N。点开看当天片单，长按补录。底部是本月的和今年的「N 次 · M 部」。
- **详情**：海报（可换）、评分、豆瓣/IMDb、短评、完整观影历史（可改可删）、影片资料。不展示剧情简介。
- **想看清单**：单独入口，不进日历也不进统计。
- **设置**：外观（浅色/深色）、备份与导出、TMDB Key。

「不打分」是合法状态：只记日期也算一次观看，分数显示为「—」。

## 评分从哪来

- **IMDb**：TMDB 拿 `imdb_id`，再走 OMDb 取分。
- **豆瓣**：没有公开 API（2019 年就关了），只能按片名+年份在豆瓣站内匹配后解析页面。这一步随时可能失效——失效时卡片上显示「—」，可以直接在详情里查看/刷新，或自己接受这个空。

抓取失败不会挡住任何一条记录：日期、评分、短评永远本地优先。

## 数据

全部本地 SQLite，无账号、无同步、无遥测。备份是一个文件，存哪由你决定（设置 → 备份与导出）。

- **Windows**：`%APPDATA%\Roaming\Tonkatsu Box\Tonkatsu Box`（目录名来自 `windows/runner/Runner.rc` 的 CompanyName/ProductName，故意没改，所以旧数据原地可用）
- **Android**：`/data/data/com.hacan359.tonkatsubox/files`，换机用内置备份

## 构建

需要 Flutter 3.38+。桌面和 Android 都从同一份代码出：

```bash
flutter pub get
flutter run -d windows            # 桌面调试

# 公开版，安装后在设置中填写自己的 TMDB Key
flutter build apk --release --target-platform android-arm64
# 产物 build/app/outputs/flutter-apk/app-release.apk
```

打包 Android 时有四个坑，都已在本仓库里处理或需要你本机配合：

1. **路径不能带中文**。AGP 会拒绝非 ASCII 路径，Dart 的 AOT 环节还会读不到 `app.dill`。`android/gradle.properties` 里已加 `android.overridePathCheck=true` 绕过前一半；后一半只能把工程放到纯英文路径再构建（例如 `C:\afterframe-build`），或用 `mklink /J` 建一个英文名的目录联接。
2. **Maven Central 在国内会 403**。仓库已在 `android/settings.gradle.kts` 和 `android/build.gradle.kts` 里优先挂阿里云镜像；插件自带的 `google()/mavenCentral()` 可以用 `~/.gradle/init.d/` 下的 init 脚本兜住（见下）。
3. **签名**：没有 `android/key.properties` 时 release 会退回 debug 签名，APK 可装但不可上架。要发布就在 `key.properties` 或环境变量 `KEYSTORE_PATH/KEYSTORE_PASSWORD/KEY_ALIAS/KEY_PASSWORD` 里给齐。
4. **不需要 NDK**：`app/build.gradle.kts` 里去掉了 `ndkVersion` 绑定，避免 AGP 自动下载 1GB 的 NDK（jni 的预编译产物够用，构建会有版本提示，可忽略）。

参考的 Gradle init 脚本（`~/.gradle/init.d/aliyun-mirrors.gradle`）：

```groovy
def REPOS = [
    'https://maven.aliyun.com/repository/public',
    'https://maven.aliyun.com/repository/google',
    'https://maven.aliyun.com/repository/gradle-plugin',
    'https://storage.googleapis.com/download.flutter.io',
]

gradle.beforeProject { p ->
    p.buildscript.repositories.clear()
    REPOS.each { u -> p.buildscript.repositories.maven { url u } }

    // included build（flutter_tools/gradle）用 settings 仓库，不能再塞 project 仓库
    if (p.gradle.parent == null) {
        p.repositories.clear()
        REPOS.each { u -> p.repositories.maven { url u } }
    }
}
```

> `flutter analyze` 在含非 ASCII 字符的路径下也会崩（analysis server 拿不到 root URI），改用 `dart analyze lib`。

## 目录

```
lib/features/diary/
  data/        仓库层 + 豆瓣/IMDb 评分服务
  models/      DiaryFilm（卡片用的聚合视图）
  providers/   Riverpod providers（片单、筛选、排序、日历、设置开关）
  screens/     首页 / 日历 / 设置 / 详情 / 搜索 / 想看 / 三 tab 外壳
  utils/       日期与分数格式化
  widgets/     海报、卡片、记录面板
packages/core/ 数据库 schema、migration v70、watch_entries / title_ratings DAO
```

观影历史存在 `watch_entries`，外部评分缓存在 `title_ratings`。`diary_genre_overrides` 保存手动修改的主次类型，人物搜索复用 `diary_tmdb_credits`。

## 已知缺口

- 只有电影和剧集；剧集只记整部剧，不记到集。
- 不做平板适配、不做分享图。
- 上游的统计、看板、Tier list、心情网格、导入导出、设备互传、多源搜索、文件夹视图、Kodi 同步、Discord RPC、游戏手柄等整块功能**已经从代码里删掉**（连同它们依赖的 15 个数据源客户端、设置项、资源图与引导流程）。代码量从 788 个文件 / 约 17.6 万行降到 74 个文件 / 约 1.2 万行。
- 界面文案只有中文（英文 arb 作为模板保留过一段时间，已随 l10n 层一起删除；日期选择器等系统控件跟随系统语言）。
- 应用 ID 仍是 `com.hacan359.tonkatsubox`，所以数据目录和旧版 Tonkatsu Box 共用一份，装上不会另起一份空库。

## License

MIT，同上游。
