# 请勿复印奶蛙 · Milkyfrog

桌面上有一只奶蛙、一只奶鸡。一分钟后，你会得到什么？

**[下载 Windows 64 位可玩版（ZIP）](https://github.com/JiahuiWangEve/DoNotPhotocopyTheNaiwa/releases/latest/download/Milkyfrog-Windows-x64.zip)**　·　[版本记录](https://github.com/JiahuiWangEve/DoNotPhotocopyTheNaiwa/releases)　·　[玩法说明](dist/玩法说明.txt)　·　[English](dist/README.txt)

完整解压，双击 **Milkyfrog.exe**。保留同目录的 **MilkyDesk.exe**，它负责空白处鼠标穿透、托盘、开机自启动和桌面图标互动。可以离线玩，无需安装 Godot。GitHub 的 **Code → Download ZIP** 提供工程源码。

![奶蛙和奶鸡正在繁育第一位新成员，桌面上有一盆绿植和进度挂件](docs/nursery.png)

## 第一局

开局已经配好第一对。点一下奶蛙，看看它能笑多久。想换个组合，就点右边的圆形进度挂件，试试让两只奶鸡凑成一对。家族里有 14 种成员、20 种配方。

在图鉴里点头像看详情，再点一次让它出场，右键收回。在设置里选「横向散步」，它们就沿一条横线左右走动。选「全桌面放养」，它们就能跑遍桌面。每种布局会记住各自的家具摆法。想安静工作，可以把它们放在其他窗口后面，按 Win + D 再去看它们。

用奶币在商店解锁番茄钟和纪念册。开启「隐藏 UI，只留角色」后，右键任意成员或双击托盘图标就能找回菜单。

## 存档和桌面

退出后，备份 `%APPDATA%\Godot\app_userdata\Milkyfrog\` 整个目录即可保留进度和纪念照。更新时把新版本解压到单独的目录，退出旧版后再启动新版。

开机自启动默认关闭。桌面图标互动依赖 Windows 资源管理器，只获取图标的位置和大小。无法获取时，角色仍会自由活动。

## 开发

用 Godot 4.6.3 标准版导入 [game/project.godot](game/project.godot)，按 F5 运行。构建完整 Windows 版还需要同版本的导出模板和 MinGW-w64。详见[构建与测试](开发说明.md#构建)。

这是表情包同人游戏，部分素材、代码和文字使用了 AI 辅助制作。[引擎及第三方许可](dist/Godot-LICENSES.txt)。
