# Vendored: venus-fire/zsh-ai

Natural-language → shell command plugin for zsh.

- Source: <https://github.com/venus-fire/zsh-ai>
  (fork of <https://github.com/matheusml/zsh-ai>)
- Fork commit: `715cc1825d854bf1feebf5f0ecd4f701bee10f18` (2026-10-30)
- License: MIT (see `LICENSE`)

Only the runtime files are vendored — `zsh-ai.plugin.zsh`, `lib/`, `LICENSE`.
Docs, tests, assets and CI stay in the upstream repo. There is no nixpkgs
package for this plugin, so it is checked in like the other `config/` dotfiles
and linked to `~/.config/zsh-ai` by `home/symlinks.nix`.

The fork adds over upstream: `lib/attach.zsh` (`@path` file attachments in a
query), `lib/history.zsh` (session command history as context), and the
`ZSH_AI_TREE_DEPTH` / `ZSH_AI_TREE_MAX` directory-tree context.

## Syncing

```sh
git clone --depth 1 https://github.com/venus-fire/zsh-ai /tmp/zsh-ai-sync
cp -r /tmp/zsh-ai-sync/{zsh-ai.plugin.zsh,lib,LICENSE} config/zsh-ai/
```

Local settings (Fireworks provider, model, API key lookup) live in
`config/zshrc.custom`, not in this directory, so a sync never clobbers them.
