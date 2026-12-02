# dotfiles

Apple Silicon Mac の開発環境を `mise bootstrap` で管理する。共通の CLI・フォントと、zsh、Git、Ghostty、Rex、Zed、Neovim の設定の配備先は [mise.toml](mise.toml) を参照。デスクトップアプリは各 Mac でインストールする。

## 初回セットアップ

1. [Homebrew](https://brew.sh/) をインストールし、インストーラーの案内に従って Command Line Tools と `brew shellenv` を設定する。
2. [mise](https://mise.jdx.dev/installing-mise.html) 2026.10.17 以降を `~/.local/bin/mise` にインストールする。更新タスクもこのパスを使う。

   ```sh
   curl -fsSL https://mise.run | sh
   export PATH="$HOME/.local/bin:$PATH"
   ```

3. リポジトリを取得し、配備先を確認してから適用する。既存ファイルと競合する場合は差分を確認して統合する。

   ```sh
   git clone https://github.com/satococoa/dotfiles.git ~/dev/src/github.com/satococoa/dotfiles
   cd ~/dev/src/github.com/satococoa/dotfiles
   mise trust
   mise bootstrap --dry-run
   mise bootstrap
   ```

4. 新しいターミナルを開き、`mise doctor` を確認する。

Rex の設定は [rex/init.lua](rex/init.lua) を編集する。Neovim の操作・プラグイン・言語サーバーは [Neovim のチートシートとガイド](nvim/README.md#チートシート) を参照。

## Git のメールアドレス

既定は個人メール。マシン固有の設定は通常ファイル `~/.gitconfig` に書く。`~/.config/git` はリポジトリへのリンクなので、`~/.gitconfig` がない状態で `git config --global` を使うと共有設定に書き込まれる。

職場 Mac では次の設定を `~/.gitconfig` に追加する。会社メールを既定にし、個人リポジトリでは [git/personal](git/personal) のメールを使う。

```gitconfig
[user]
    email = 会社メール

[includeIf "gitdir:~/dev/src/github.com/satococoa/"]
    path = ~/.config/git/personal
```

`gitdir:` は Git 管理ディレクトリを参照するので、別の場所に作った worktree にも元リポジトリの設定が効く。会社・個人それぞれのリポジトリで `git var GIT_AUTHOR_IDENT` と `git var GIT_COMMITTER_IDENT` を確認する。想定と異なる場合は `git config --show-origin --get-all user.email` と環境変数 `GIT_AUTHOR_EMAIL`・`GIT_COMMITTER_EMAIL` を確認する。

## 日々の更新

```sh
mise -C ~/dev/src/github.com/satococoa/dotfiles run update
```

未コミットの変更がない `main` で実行する。タスクは `git pull --ff-only`、mise 本体の更新、bootstrap、宣言済みパッケージの更新、その Mac の mise ツールの更新を順に行う。定期実行では `$HOME/.local/bin/mise` を指定し、PATH に `/opt/homebrew/bin` と `/opt/homebrew/sbin` を含める。

現在のチェックアウトを使う場合は、リポジトリ直下で `mise bootstrap` を実行すると設定と不足パッケージを配備できる。パッケージと mise ツールも更新する場合は `mise run apply-updates` を使う。

## パッケージの追加と削除

| 用途 | 追加方法 |
| --- | --- |
| 全 Mac で使う CLI・ライブラリ | dotfiles 内で `mise bootstrap packages use brew:パッケージ名` |
| 全 Mac で使うフォント・cask 配布の CLI | dotfiles 内で `mise bootstrap packages use brew-cask:パッケージ名` |
| Mac ごとのランタイム・mise ツール | `mise use -g node@lts` など。Codex CLI は `mise use -g npm:@openai/codex` |
| プロジェクト固有のランタイム | 対象プロジェクトで `mise use ruby@3.4` など |
| その Mac だけの Homebrew パッケージ | `brew install パッケージ名` |

共通パッケージを追加したら `mise.toml` の差分を確認してコミット・push する。他の Mac には日々の更新で反映される。手動で追加した Homebrew パッケージは個別に更新する。共通パッケージの依存として更新される場合もある。

管理を終了するには `mise.toml` から宣言を削除する。インストール済みのパッケージが不要になったら、各 Mac で依存を確認して削除する。
