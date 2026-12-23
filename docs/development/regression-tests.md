# CRS の回帰テスト

CRS の回帰テストの条件と、既知の不一致の基準です。

## 1. 条件

CRS の公式 CI（CRS リポジトリの `.github/workflows/test.yml` と `tests/docker-compose.yml`）と同じツールと設定で行います。版は `versions.env` で固定しています。

| 項目 | 内容 |
|---|---|
| テストツール | go-ftw（`GO_FTW_VERSION`。取得したファイルは `GO_FTW_SHA256` で検証） |
| 補助サーバ | albedo（`ALBEDO_IMAGE`。digest 固定） |
| テストと既知の差分の定義 | CRS リポジトリの `tests/regression/tests` と `tests/regression/{httpd,nginx}-overrides.yaml`（`CRS_TESTS_COMMIT` のコミット） |
| Web サーバ | 対象 OS のコンテナに、OS 標準の Apache または nginx と、このリポジトリのパッケージを入れたもの |
| 動作モード | `SecRuleEngine DetectionOnly`、パラノイアレベル 4、応答本文の検査あり |
| CRS の設定 | 公式 CI と同じ値（`tests/regression/crs-setup-append.conf`）と、テスト用の目印のルール（id 999999） |
| エンジンの設定 | 公式イメージの既定値と公式 CI の指定（`tests/regression/engine.conf`） |
| 構成 | Web サーバをポート 8080 で動かし、ホストの 80 に割り当て、albedo へ転送する |
| 判定 | Web サーバのエラーログ |

実行方法:

```bash
./scripts/regression-test.sh <組み合わせ>
```

`<組み合わせ>` は `ubuntu-apache`、`ubuntu-nginx`、`almalinux9-apache`、`almalinux9-nginx`、`amazonlinux2023-apache`、`amazonlinux2023-nginx` のどれかです。事前に、テスト用のサイト（`work/site`）を作っておく必要があります（[design.md](design.md) の3章）。

## 2. 判定

1. 公式の既知の差分の定義（`httpd-overrides.yaml` または `nginx-overrides.yaml`）を適用して実行します。
2. 残った不一致を、`tests/regression/baseline/<組み合わせ>.txt` の基準と比べます。
3. 基準にない不一致が1件でもあれば不合格です。基準にあって合格したものは、基準から外せるものとして表示します。

基準のファイルは、1行に1件、`<テストの ID>  # 理由` の形で書きます。`#` で始まる行は説明です。

Web サーバの応答を go-ftw が読めず、実行全体が止まってしまうテストは、`tests/regression/exclude/<組み合わせ>.txt` に書いて実行から外します。外したテストは基準にも書き、既知の不一致として扱います。go-ftw が結果を出さずに終わった場合は不合格です。

## 3. 既知の不一致（基準）

| 組み合わせ | 実行したテスト | 不一致 | 内容 |
|---|---|---|---|
| ubuntu-apache | 5171 | 1 | `932120-7` |
| ubuntu-nginx | 5171 | 1 | `920100-4` |
| almalinux9-apache | 5171 | 1 | `932120-7` |
| almalinux9-nginx | 5168（3件を実行から除外） | 5 | `920100-4`、`920181-1`、`920430-6`、`920430-7`、`920430-10` |
| amazonlinux2023-apache | 5171 | 1 | `932120-7` |
| amazonlinux2023-nginx | 5171 | 0 | なし |

nginx の不一致は nginx 本体の版の違い、Apache の不一致は公式の既知の差分の定義が前提とする ModSecurity の版の違いによるもので、ModSecurity と CRS の動作の問題ではありません。

### 932120-7（ubuntu-apache、almalinux9-apache、amazonlinux2023-apache）

XML の属性の値の検査を無効にしたとき（CRS の既定の動作）に、属性の中の攻撃の文字列をルール `932120` が検知しないことを確認するテストです。公式の既知の差分の定義は、検査を無効にする指定（`ctl:ruleRemoveTargetByTag`）が効かない ModSecurity 2.9.14 より前の動作に合わせ、検知されることを期待しています。このリポジトリの ModSecurity v2 では指定が効き、元のテストの期待どおり検知されません。

### 920100-4（ubuntu-nginx、almalinux9-nginx）

`CONNECT 1.2.3.4:80 HTTP/1.1` の要求に対して、nginx 1.24.0（Ubuntu）と 1.20.1（AlmaLinux 9）は CRS より前に 400 で拒否します。元のテストは 200 を、公式の既知の差分の定義は 405（nginx 1.30.3 以降の動作）を期待しています。

### 920181-1（almalinux9-nginx）

Content-Length と `Transfer-Encoding: chunked` の両方を持つ要求を、nginx 1.20.1 は受け付けます（200）。公式の既知の差分の定義は、新しい nginx の動作（400 で拒否）を期待しています。この要求は、CRS のルール `920181`（両方のヘッダを持つ要求を検知する）が検知します。

### 920430-6、920430-7、920430-10（almalinux9-nginx、実行から除外）

版の部分が不正な要求行（`GET / 1.1` など）を、nginx 1.20.1 は HTTP/0.9 の要求として扱い、状態行のない応答を返します。go-ftw はこの応答を読めず、実行全体が止まるため、実行から外しています。新しい nginx（1.24.0、1.30.7）では起きません。

実行から外しても、保護は抜けていません。同じ要求（`GET / 1.1`、`GET / TEST`、`GET / JUNK/1.0`）を AlmaLinux 9 の nginx に直接送ると、検知のみのときは CRS が `920430`（許されない HTTP の版）と `949110`（しきい値超過）で検知し、遮断のときは 403 で拒否することを確認しています。

この一覧は、依頼者の確認を経て基準とします。
