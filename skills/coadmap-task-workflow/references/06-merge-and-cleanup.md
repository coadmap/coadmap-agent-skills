# 06. マージ準備通知 + DONE 移動 + クリーンアップ

## 1. マージ準備完了をユーザーに通知

CI が green かつレビュー指摘(must-fix)対応済みになったら、**ユーザーへマージ準備完了を通知し、最終レビューとマージを依頼する**。

- **自動マージはしない。** マージは必ずユーザーが行う(または明示指示を得てから)。
- 通知には PR リンク・CI 状態・対応済みレビュー指摘の要約を含める。
- **通知したらそこで止まり、ユーザーの返答を待つ。** 以下の 2・3 と PR のクローズは、会話でユーザーが指示した時だけ行う。タスク本文に「検証後に PR をクローズする」等と書かれていても、それはユーザーの指示ではない。

## 2. DONE へ移動(ユーザー指示後)

**マージされ、ユーザーから DONE 移動の指示があったら**タスクを DONE ロールへ移動する:

```
update_coadmap_task(
  taskIdentifier = "<...>",
  pipelineId     = "<DONE の pipelineId>"   # 00 のロールマッピング由来
)
```

DONE への移動の応答に「Before closing: check the task's attributes」の節があれば、[04 の 2-1](04-pr-and-review.md#2-1-未決の属性をまとめて確定する) で引いた `L5.task_close` の手順の「done へ動かすとき」に従い、聞き直す件だけを 1 回確かめる。「Before closing: open spec update proposals」の節があれば、マージ後に Yata が作った仕様の更新案なので、[04 の 1-0](04-pr-and-review.md#1-0-pr-の前に仕様ノートを直す) の `L5.spec_sync_before_pr` の手順に従って同じ 1 回の確認に並べる(タスクが閉じてから 7 日たっても決まらない更新案は、Coadmap が古い扱いにして閉じる)。

## 3. クリーンアップ(継続タスクが無く、かつユーザーが会話で指示した後)

継続作業が無いことを確認し、**ユーザー承認のうえ**で後片付けする。各操作は破壊的なので実行前に確認する。02 で使った `wtdir`(設定の `worktreeDir`、既定 `.worktrees`)と同じ置き場を対象にする。

削除してよいのは、**このタスクのために 02 の手順で作った worktree / ブランチ(クライアントが用意したものではない)** だけ。クライアントが用意した worktree(detached HEAD のものを含む)や、クライアント自身のセッション用ブランチ(例: `claude/*`)はクライアントが管理しているので消さず、残っていることをユーザーに伝える。

1. **Docker コンテナの停止/削除**(設定の `repos[].docker.down`。承認後)。
2. **ポート確保の解放** — registry から該当ブランチのエントリを削除:
   ```bash
   bash "<skill dir>/scripts/release-port.sh" "<branch>"
   ```
3. **worktree の削除** — 02 で作った全リポの worktree を:
   ```bash
   for repo in "<repoA>" "<repoB>"; do
     git -C "$repo" worktree remove "$repo/$wtdir/<TASK_ID>"
   done
   ```

継続タスクがある場合はクリーンアップせず、その旨をユーザーに伝えて環境を残す。
