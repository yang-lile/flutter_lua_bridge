# Using it with an AI assistant

[`skills/flutter-lua-bridge/SKILL.md`](https://github.com/yang-lile/flutter_lua_bridge/blob/main/skills/flutter-lua-bridge/SKILL.md)
teaches an AI coding assistant to integrate and use this library: what to
write, what to regenerate, and the contract rules. For Claude Code, copy the
directory of the newest release into your project (not `main`, which may be
ahead of the packages you install):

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

The skill describes that release, so install the same version of the
packages, on a current Flutter, and run the commands again after
upgrading them.

Other assistants can read the same file as instructions.
