# 00. Orientation(タスク・コンテキスト取得 / 本人特定 / プロジェクト設定)

タスク着手前に「誰が・どのタスクを・どのワークスペースで・どのリポ構成で」を確定する。`<skill dir>` は SKILL.md の「パスの約束」を参照。

## 1. タスク識別子の確定

ユーザー入力(プロンプト)、それが無ければ現在のブランチ名(`git branch --show-current`)からタスク識別子を抽出する:

```bash
printf '%s' "<ユーザー入力 or ブランチ名>" | bash "<skill dir>/scripts/extract-task-id.sh"
```

- 出力が URL ならそのままタスク URL として使う。
- 出力が displayId(`CMDEV-9618` / `development_coadmap-36`)なら後段の MCP 取得に使う。ブランチ名は慣例上小文字だが、スクリプトが大文字化して返す。
- 空なら、ユーザーにタスク ID/URL を尋ねる。

## 2. プロジェクト設定の読み込み

```bash
CFG="$(bash "<skill dir>/scripts/read-config.sh")"
```

`.coadmap/workflow.json`(仕様は [configuration.md](configuration.md))があれば、以降のフェーズはその値を優先する。無ければ `{}` が返るので、必要になった項目をその都度ユーザーに確認し、**確認した内容は `.coadmap/workflow.json` に書いて次回以降の再ヒアリングを無くす**(ファイル作成・更新はユーザー承認後)。

## 3. タスク情報・プロジェクトコンテキストの取得(MCP)

1. `get_coadmap_task_dependency(<タスク URL / displayId / [ns-NN] title / global ID>)` でタスク本体(タイトル・説明/ゴール・受け入れ条件・現在パイプライン・既存のアサイン/見積もり など)と、現在パイプラインの ID(`identity.workspacePipelineId`)を取得する。
   - Coadmap MCP のサーバーが複数ある場合は、この呼び出しで使うサーバーを決める(SKILL.md「MCP ツールの呼び方」)。
   - displayId しか無い場合もここで raw UUID / global ID とタスク URL(`taskUrl`)を得ておく(後段のコメント投稿・PR リンクで使う)。
   - ワークスペースのタスク一覧を取得して対象を探さない。一覧は大きく、ツール出力の上限を超えて途中で切れる。
   - コメントの多いタスクなどで応答が切り詰められたりファイルに保存されたりした場合は、保存された出力から必要なフィールドだけを `jq` などで抜き出す。欠けた値(`identity.workspacePipelineId`・`taskUrl`・各 ID)を推測で埋めない。
2. タスクが属する workspace を特定する。タスクの応答には workspaceId が無いので、パイプライン ID で突き合わせる:
   - `get_coadmap_workspaces` で候補を列挙し、タスク URL(無ければ 1 で得た `taskUrl`)`https://<host>/<namespace>/tasks/...` の namespace で必ず絞る。
   - 絞った候補ごとに `get_coadmap_workspace_context(workspaceId)` を呼び、`pipelines` に `identity.workspacePipelineId` を含むものを対象 workspace とする。
   - 該当が 0 個または 2 個以上ならユーザーに確認する。workspace のタイトルやタスク ID の接頭辞から推測しない。
3. 対象 workspace の context(**pipelines / members / sprints / estimateValues / labels / epics / releases**)を以降のフェーズで使う。
4. 1 の応答に「Open task attribute suggestions」の節(Coadmap の AI(Yata)が出した、タスクの属性 = 機能・見積りなどの未決の候補。応答の文として返り、JSON には入らない)があれば、件数と属性を控えておく。ここでは確定しない。作業で分かることを根拠に足せるので、PR を出した後にまとめて確かめる([04 の 2-1](04-pr-and-review.md#2-1-未決の属性をまとめて確定する))。
5. 1 の応答に「Open spec update proposals」の節(前の PR のマージ後に Yata が作った、タスクの機能の仕様ノートの未決の更新案)があれば、件数と対象のノートを控えておく。ここでは決めない。PR の前に仕様ノートを直すとき([04 の 1-0](04-pr-and-review.md#1-0-pr-の前に仕様ノートを直す))の材料にし、決めるのは属性と同じく PR を出した後に 1 回でまとめて確かめる([04 の 2-1](04-pr-and-review.md#2-1-未決の属性をまとめて確定する))。

## 4. 本人アカウントの解決(learn & remember)

accountId は Coadmap の接続先ごとに別なので、タスク URL(無ければ `taskUrl`)のホストをキーにする:

```bash
bash "<skill dir>/scripts/resolve-identity.sh" "<host>"   # 例: coadmap.com
```

- **exit 0 + accountId 出力**: 記憶済み。その accountId をアサインに使う。
- **exit 3(出力なし)**: 未登録。以下で確定する:
  1. `git config user.email` で現在の email を取得(このセッションの作業者)。
  2. 3 で取得した workspace context の `members` から email 一致候補を提示し、ユーザーに本人アカウントを確認する。
  3. 確定したら保存して以後再利用する(ユーザー単位の記憶なので `~/.coadmap/task-flow.json` に入る):
     ```bash
     bash "<skill dir>/scripts/save-identity.sh" "<host>" "<accountId>" "<email>" "<displayName>"
     ```

## 5. パイプラインロールの特定(DOING / IN_REVIEW / DONE)

ロール対応はワークスペース単位でチーム共通の事実なので、プロジェクト設定 `.coadmap/workflow.json` の `pipelineRoles[<workspaceId>]` に持つ。

1. 設定にあればそれを使う: `jq -r --arg ws "<workspaceId>" '.pipelineRoles[$ws] // empty' <<<"$CFG"`
2. 無ければ workspace context の `pipelines` を見る。**role / type 等のロール相当フィールドがあれば**自動マッピングする。
3. それでも判別できなければユーザーに各ロールのパイプラインを確認し、承認のうえで設定に記録する(次回以降、同じリポのメンバー全員が再ヒアリング不要になる):
   ```bash
   bash "<skill dir>/scripts/save-pipeline-roles.sh" "<workspaceId>" "<DOING pid>" "<IN_REVIEW pid>" "<DONE pid>"
   ```

## 6. 結果の要約

タスク(ID・タイトル・URL)、ワークスペース、パイプラインロール、本人アカウント、読み込んだプロジェクト設定をユーザーに一度要約してから次フェーズへ進む。未決の属性の候補(3-4)・仕様の更新案(3-5)があれば、その件数と「PR を出した後にまとめて確認する」ことも添える。
