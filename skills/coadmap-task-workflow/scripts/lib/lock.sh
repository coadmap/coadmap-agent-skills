#!/usr/bin/env bash
# 状態ファイルの read-modify-write を直列化するファイルロック。source して使う。
#   acquire_lock "<file>.lock"   # 取得できなければ非ゼロ終了。EXIT で自動解放。
# macOS には flock が無いので、noclobber のリダイレクト(O_EXCL での新規作成)のアトミック性に頼る。
# mkdir は使わない。Ubuntu 26.04 の uutils coreutils の mkdir には、同時に呼ぶと既にある
# ディレクトリでも成功を返すことがある不具合が報告されている(uutils/coreutils#13970)。
# クリティカルセクションは一瞬なので、1 分以上残っている lock は SIGKILL 等で取り残された
# ものとみなして回収する。ディレクトリの回収は、mkdir を使っていた版が残した lock のため。
acquire_lock() {
  local lock="$1" _i
  find "$lock" -maxdepth 0 -type f -mmin +1 -exec rm -f {} + 2>/dev/null || true
  find "$lock" -maxdepth 0 -type d -mmin +1 -exec rmdir {} + 2>/dev/null || true
  for _i in $(seq 1 2000); do
    if (set -o noclobber; : > "$lock") 2>/dev/null; then
      # local は EXIT の時点で消えているので、パスをグローバルに控えて trap から読む
      _COADMAP_LOCK="$lock"
      trap 'rm -f "$_COADMAP_LOCK"' EXIT
      return 0
    fi
    sleep 0.01
  done
  echo "failed to acquire lock ($lock)" >&2
  return 1
}
