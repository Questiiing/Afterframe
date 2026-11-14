# 余帧 · Afterframe

一个只做一件事的观影日记：**把看过的电影记下来——什么时候看的、打了几分、写了什么**。

这是 [Tonkatsu Box](https://github.com/hacan359/tonkatsu_box) 的 fork（MIT）。原项目是一个覆盖九类媒体的收藏管理器；余帧把它砍到只留电影和剧集，删掉进度追踪、看板、Tier list、统计图表、多源搜索那一整套，只保留「看完了，记一笔」这条最短路径，再补上豆瓣和 IMDb 评分。

## 它做什么

- **添加一部看过的**：搜片名（TMDB 中文）→ 选片 → 选日期、打分、写短评。搜不到可以手动建卡（只填片名和日期），海报和评分以后再补。
- **每次观看都是一条独立记录**：同一部片看两遍 = 一张卡片 + 两条记录，日历上出现两次，统计里算 2 次 / 1 部。
- **首页**：两列海报卡片，每页 10 张。卡片上六个字段——片名、年份、我的分、豆瓣、IMDb、重看次数角标、最近观看日期。可按最近看完 / 我的评分 / 豆瓣 / 片名排序，按电影·剧集筛选。
- **日历**：格子直接放海报缩略图，一天多部就是几条色带，角标 ×N。点开看当天片单，长按补录。底部是本月的和今年的「N 次 · M 部」。
- **详情**：海报（可换）、评分、豆瓣/IMDb、短评、完整观影历史（可改可删）、影片资料。不展示剧情简介。
- **想看清单**：单独入口，不进日历也不进统计。
- **设置只有四项**：豆瓣评分开关、IMDb 评分开关、外观（浅色/深色）、备份与导出。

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

# 搜索走 TMDB，必须把 key 编进去，否则搜什么都是「还没配置 TMDB Key」
flutter build apk --release --target-platform android-arm64 \
  --dart-define=TMDB_API_KEY=<你的 TMDB v3 key>
# 产物 build/app/outputs/flutter-apk/app-release.apk
```

**TMDB key 从哪来**：在 <https://www.themoviedb.org/settings/api> 免费申请一个（注册账号 → 设置 → API → 申请开发者 key，填个人用途即可立刻拿到 32 位十六进制串）。也可以装好之后在 App 里「设置 → TMDB Key」直接粘贴，不用重新打包 —— 用户填的 key 优先于编译进去的内置 key。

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

数据库层面新增两张表：`watch_entries`（每次观看一行：日期、评分、短评）和 `title_ratings`（豆瓣/IMDb 缓存，每部片一行）。

## 已知缺口

- 只有电影和剧集；剧集只记整部剧，不记到集。
- 不做平板适配、不做分享图。
- 上游的统计、看板、Tier list、心情网格、导入导出、设备互传、多源搜索、文件夹视图、Kodi 同步、Discord RPC、游戏手柄等整块功能**已经从代码里删掉**（连同它们依赖的 15 个数据源客户端、设置项、资源图与引导流程）。代码量从 788 个文件 / 约 17.6 万行降到 74 个文件 / 约 1.2 万行。
- 界面文案只有中文（英文 arb 作为模板保留过一段时间，已随 l10n 层一起删除；日期选择器等系统控件跟随系统语言）。
- 应用 ID 仍是 `com.hacan359.tonkatsubox`，所以数据目录和旧版 Tonkatsu Box 共用一份，装上不会另起一份空库。

## License

MIT，同上游。