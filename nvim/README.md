# Rex で使う Neovim

[キーバインド早見表](CHEATSHEET.md) — ファイルツリーから開く、複数ファイルを行き来する、分割して読む。

対象の Git worktree に移動し、`nvim README.md` または `nvim` で起動する。ファイルを開いてノーマルモードで Space を押すと、約 0.2 秒後にそのバッファで使える操作が出る。続けてキーを押して実行し、Esc で閉じる。表示名はマッピングの `desc` が正本。

| Space の次のキー | 操作 |
| --- | --- |
| e / o | 左にファイルツリー、右にアウトラインを開閉。各欄の Enter で移動 |
| f / g / b | ファイル検索、全文検索、バッファ選択。入力で絞り込み、Enter で開く |
| s / d / r | ワークスペースのシンボル検索、定義、参照。対応する LSP の接続時に表示 |
| = | LSP で手動整形 |
| p | Markdown の右プレビューを開閉する |

### 独自コマンド

| コマンド | 操作 |
| --- | --- |
| `:PluginsUpdate` | 全プラグインの更新を確認。差分を読んで `:w` で適用 |
| `:PluginsUpdate vellum.nvim` | 指定したプラグインだけ更新を確認。名前は Tab で補完 |
| `:LspSuggest` | 現在のファイルに対応する言語サーバーの候補・導入方法・接続状況を確認 |

### よく使う操作

特記のないキーはノーマルモードで使う。

| やりたいこと | 操作 |
| --- | --- |
| 編集・保存・終了 | `i` で挿入、`Esc` で戻る。`:w` で保存、`:q` で閉じる |
| 取り消し・やり直し | `u` / `Ctrl-r` |
| 行のコピー・貼り付け | `yy` でコピー、`p` で下に貼り付け |
| 文書内を検索 | `/検索語` → Enter。`n` で次、`N` で前 |
| 分割間を移動 | `Ctrl-w` に続けて `h`（左）または `l`（右） |
| ジャンプ履歴を戻る・進む | `Ctrl-o` / `Ctrl-i` |
| LSP の説明・補完 | `K` でホバー。挿入モードで `Ctrl-x Ctrl-o` を押して補完 |
| Vellum で図やリンクを確認 | プレビューで Enter。図は全画面で `+` / `-` で拡大・縮小、`q` で戻る。リンクでは移動先を開く |

他のペインで編集すると、フォーカス復帰時・バッファ切替時・入力の休止時にディスクを確認する。同時編集の警告が出たら手元の変更を確認する。削除・移動後はツリーから新しいパスを開く。

## 構成

既定の配色は Catppuccin Frappé。

which-key は操作ガイド、mini.pick は検索、nvim-tree は左のツリー、aerial は右のアウトラインを担当する。aerial は Markdown の見出しを言語サーバーなしでも扱える。nvim-lspconfig は標準 LSP クライアントの起動設定、Vellum は文書全体のプレビュー、gitsigns は行ごとの Git 差分を担当する。Markdown と Lua の構文解析には Neovim 同梱のパーサーを使い、その他の言語は標準の構文ハイライトも利用する。

## 言語サーバー

プロジェクトの mise 環境を有効にしたシェルから Neovim を起動する。Mason は Neovim 専用の実行ファイルを管理し、既存の PATH を優先する。初回に自動で入れるのは、未導入の Lua LSP だけ。

| 言語 | 導入・更新例 |
| --- | --- |
| Lua | `lua-language-server` がなければ Mason が起動時に導入する。初回の導入が終わったら Lua ファイルを開き直す |
| Go | 必要な Mac だけ `:MasonInstall gopls`。完了後 Neovim を起動し直す。Go 本体は mise で管理する |
| TypeScript / JavaScript | TS 6 以前は必要な案件だけ `pnpm add -D typescript-language-server`。既存の TypeScript バージョンは維持する。TS 7 以降はプロジェクトの `tsc --lsp` を使うので追加のサーバーは不要。モノレポではワークスペースルートに置く |
| Ruby | 対象の mise 管理 Ruby で `gem install ruby-lsp`。既存の Gemfile で管理している案件はその運用を維持する |
| Markdown | 見出し一覧と表示切替にサーバーは不要。文書間のリンク補完が必要な Mac だけ `mise use -g marksman` |

Mason のインストール状況と更新は `:Mason` で確認する。同じサーバーを Homebrew と Mason に重複登録しない。

新しい言語を開いたときは `:LspSuggest` で、現在のファイルタイプに対応する LSP の候補と導入方法を確認できる。Neovim 標準ではなく dotfiles のコマンド。候補が複数出ることがあり、案件に適したものを選ぶ。このコマンドは表示だけで、インストールやプロジェクトの変更は行わない。

ファイルタイプと LSP 定義のプロジェクト目印から候補を絞れたときは、実行ファイルの不足や未有効化を案内する。設定済みのサーバーが初期化前に異常終了したときも、確認先を表示する。同じ案件の同じ問題は Neovim の起動中に一度だけ。単独ファイル、候補が曖昧な場合、未登録の言語、通常の起動待ちでは自動通知しない。必要なら `:LspSuggest` で候補と実際の接続状況を確認する。

LSP 操作が出ないときは `:checkhealth vim.lsp` で接続と実行ファイルを確認する。ファイル検索・全文検索の基点は開いたファイルに最も近い .git（worktree の .git ファイルを含む）。リポジトリ外ではカレントディレクトリを使う。

## 配備・更新・復旧

dotfiles で `mise bootstrap` を実行する。初回起動には GitHub 接続が必要。標準の vim.pack が nvim-pack-lock.json のリビジョンを取得する。プラグインの明示的な更新は `:PluginsUpdate` （個別更新はプラグイン名を Tab 補完）で差分を確認し、`:w` で適用し、起動・操作を確認してロックファイルをコミットする。同梱パーサーは Neovim 本体とともに dotfiles の通常の更新フローで更新される。

問題があれば `nvim --clean` で切り分け、`:messages` と `:checkhealth` を確認する。更新を戻すには dotfiles で対象のコミットを revert し、Neovim で `:lua vim.pack.update(nil, { offline = true, target = 'lockfile' })` を実行してロックと実体を揃える。詳細は `:help vim.pack.update()`。

Vellum の導入・更新時には Node.js と npm を使ってレンダラーをビルドする。失敗時は `:messages` で原因を確認し、`:Vellum build` で再試行する。`:checkhealth vellum` で端末検出とレンダラーを確認できる。Rex での画像表示は実機確認が必要。
