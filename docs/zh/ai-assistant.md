# 配合 AI 助手使用

[`skills/flutter-lua-bridge/SKILL.md`](https://github.com/yang-lile/flutter_lua_bridge/blob/main/skills/flutter-lua-bridge/SKILL.md)
教 AI 编程助手集成和使用本库：该写什么、该重新生成什么，以及契约规则。对于 Claude Code，把最新版本的这个目录复制到你的项目中（不要用 `main`，它可能比你安装的包更新）：

```sh
repo=https://github.com/yang-lile/flutter_lua_bridge
tag=$(git ls-remote --tags --refs --sort=-v:refname "$repo" 'flutter_lua_bridge/*' \
  | head -n 1 | cut -f 2 | sed 's#refs/tags/##')
git clone --quiet --depth 1 --branch "$tag" "$repo" .flb-skill
mkdir -p .claude/skills
cp -R .flb-skill/skills/flutter-lua-bridge .claude/skills/
rm -rf .flb-skill
echo "installed the skill of $tag"
```

这个 skill 描述的是该版本，所以请安装同一版本的包，使用当前的 Flutter，并在升级包之后重新运行上面的命令。

其他助手也可以把同一个文件当作指令来读。
