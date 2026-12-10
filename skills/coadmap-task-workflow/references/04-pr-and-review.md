# 04. PR 作成(タスクリンク) + IN_REVIEW 移動 + レビュー

## 1-0. PR の前に仕様ノートを直す

コードを変えた作業では、PR を作る前に `lookup_coadmap_reference(key = "L5.spec_sync_before_pr")` で「PR を出す前に仕様ノートを直す」の手順を引き、それに従ってタスクの機能の仕様ノートを変えた振る舞いに合わせる。マージ後に Coadmap の AI(Yata)が同じノートを照らし合わせるので、ここで直しておけば更新案が溜まらない。手順の正本は Coadmap の使い方の説明書の 1 か所だけで、ここには写さない。

- ノートを書き換える前に、直す節と直した後の文をユーザーに示して承認を得る(SKILL.md「絶対に守るルール」)。PR の push・作成の承認とまとめて 1 回で聞いてよい。
- 直したノートは PR の body に 1〜2 行で書く(ノートへのリンクを添える)。
- 説明書にその節が無い(`lookup_coadmap_reference` が見つからないと返す)接続先では、この手順を飛ばす。

## 1. PR 作成

- 作成前に base を最新化(`git fetch` + 既定ブランチ取り込み)し、リポのコード品質ゲート(設定の `qualityGate[]`、無ければ `CLAUDE.md` / `AGENTS.md` に書かれた lint / type / test)を通す。
- push 先と PR のタイトル / body を示し、**ユーザー承認後**に `git push` と `gh pr create` を実行する。
- コミット・push の前に `git status` で差分を確かめ、`.coadmap/workflow.json` はステージしない。共有するかどうかはユーザーが別途決めることなので、頼まれた時だけタスクとは別にコミットする。
- サンドボックス内で `git push` / `gh` が認証エラー(`Permission denied (publickey)` / `The token in default is invalid` など)で失敗したら、`gh auth login` などの再ログインを勧めない。サンドボックスが ssh-agent やキーチェーンへのアクセスを遮っているだけで、資格情報自体は正常なことが多い。そのコマンドをサンドボックス外で実行する承認をユーザーに求める。

### 1-1. body 組み立て(タスクリンクは body の1行目)

- **PR body の1行目に必ずタスクリンクを Markdown で入れる**:

  ```
  [[<TASK_ID>] <TASK_TITLE>](<task URL>)
  ```

  `<task URL>` は 00 で取得済みのものを使う(例: `[[CMDEV-9618] チャット画面の…](https://coadmap.com/ws/tasks/VGFzazoxMjM=)`)。
  未取得なら 00 に戻って MCP で取得する。Coadmap MCP が使えなければ、タスク URL とタイトルをユーザーに尋ねる。**リンク無しで作成してはならない。**
- リポに PR テンプレート(`pull_request_template.md`)がある場合も、タスクリンクは**テンプレート構造より前の1行目**に置き、その下にテンプレートに沿った本文を続ける。テンプレートを優先してタスクリンクを省略しない。
- 複数リポにまたがる場合は**各リポの PR すべて**にタスクリンクを入れる。
- hooks が有効な環境では PreToolUse hook(`guard-pr-task-link.sh`)がタスクリンクの無い `gh pr create` をブロックする。ブロックされたらリンクを入れて再実行する。タスクと無関係な PR に限り、**コマンド先頭に** `COADMAP_PR_NO_TASK=1 gh pr create ...` と付けてバイパスできる(`export` では効かない)。hooks が無い環境でも次の 1-2 で同じことを担保する。

### 1-2. 作成後の検証(必須)

PR 作成直後に body を読み戻し、タスクリンクが1行目に入っているか必ず確認する。PR 作成前の検査(hooks が使える環境)は付け忘れを拾うためのもので、作成経路や後からの書き換えまでは見ないため、ここが最終確認になる:

```bash
gh pr view <PR番号> --json body -q .body | head -3
```

無ければ修正後の body(先頭にタスクリンク行を追加したもの)を示し、承認を得て `gh pr edit <PR番号> --body-file <修正後body>` で直す。

### 1-3. クロスリポの相互参照(フル形式必須)

複数リポにまたがる場合は各リポで PR を立て、相互に参照を張る。このとき:

- **素の `#119` 形式は禁止**。GitHub 上では参照を書いたリポ自身の #119 に解決されてしまい、別リポの PR には紐づかない。
- 必ず **`owner/repo#番号` のフル形式**か **PR の完全 URL** を使う。

```markdown
## Related PRs
- org/backend#456 (BE)
- org/frontend#119 (FE)
```

## 2. IN_REVIEW へ移動

PR 作成後、タスクを IN_REVIEW ロールのパイプラインへ移動する(ユーザー承認後):

```
update_coadmap_task(
  taskIdentifier = "<...>",
  pipelineId     = "<IN_REVIEW の pipelineId>"   # 00 のロールマッピング由来
)
```

### 2-1. 未決の属性をまとめて確定する

IN_REVIEW への移動の応答に「Before closing: check the task's attributes」の節があれば、`lookup_coadmap_reference(key = "L5.task_close")` で「タスクを閉じる前に」の手順を引き、それに従って閉じる前に 1 回だけ、属性をまとめてユーザーに確かめる。節が無ければ(MCP が古い・未決も空きも無い)何もしない。
同じ応答に「Before closing: open spec update proposals」の節(仕様の更新案)があれば、1-0 で引いた `L5.spec_sync_before_pr` の手順に従い、属性と同じ 1 回の確認に並べて承認・却下・後でをユーザーに確かめる。手順の正本は Coadmap の使い方の説明書の 1 か所だけで、ここには写さない(写すと説明書が直っても古い手順が残る)。

## 3. レビュー

レビューの観点は [review-checklist.md](review-checklist.md) に集約してある。実行方法は環境で選ぶ:

- **subagent を spawn できる環境(Claude Code など)**: `coadmap-pr-reviewer` agent(または agents team のレビュー担当)に **PR 番号 / 対象リポ / タスク要件 / review-checklist.md の本文** を渡してレビューさせる。subagent は plugin のファイルパスを知らないので、チェックリストはパスではなく本文をプロンプトに含める。担当が既にいる場合は重複レビューを避ける。
- **subagent が無い環境(Codex など)**: 自分で `gh pr diff <pr>` を読み、review-checklist.md の観点で **実装した時とは別の立場**からレビューし、同じ返却フォーマットで結果をまとめる。

レビュー結果のうち **must-fix(対応必須)** は **このセッションで対応**し、修正内容を示して承認を得てから再 push する。nit は任意。verdict が needs-changes の間はマージ準備に進まない。
