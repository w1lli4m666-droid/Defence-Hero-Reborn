# Defence Hero Reborn MOD 配置

程序会按顺序寻找以下文件并覆盖内置数据：

1. 项目目录 `mods/content_override.json`（Godot 编辑器调试）
2. Godot 用户数据目录 `mods/content_override.json`
3. Windows 游戏 EXE 旁边的 `mods/content_override.json`（推荐给玩家）

把 `content_override.example.json` 复制并改名为 `content_override.json` 即可启用。
只需写想修改的字段；也可以使用一个全新的 ID 添加内容。配置分类为
`heroes`、`units`、`skills`、`meta_cards`、`projectiles`、`effects`、`sounds` 和 `settings`。单位可通过
`projectile`、`attack_sound`、`hit_effect` 字段引用战斗表现配置。

原作图像的本地路径位于 `res://assets_local/original/`。发布 MOD 时应确保自己
拥有所使用美术、音乐与文字的授权。
