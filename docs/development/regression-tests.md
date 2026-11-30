# CRS の回帰テスト

CRS の回帰テスト（TST-6、TST-7）の条件と、既知の不一致の基準です。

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

`<組み合わせ>` は `ubuntu-apache`、`ubuntu-nginx`、`almalinux9-apache`、`amazonlinux2023-apache` のどれかです。事前に、テスト用のサイト（`work/site`）を作っておく必要があります（[design.md](design.md) の3章）。

## 2. 判定

1. 公式の既知の差分の定義（`httpd-overrides.yaml` または `nginx-overrides.yaml`）を適用して実行します。
2. 残った不一致を、`tests/regression/baseline/<組み合わせ>.txt` の基準と比べます。
3. 基準にない不一致が1件でもあれば不合格です。基準にあって合格したものは、基準から外せるものとして表示します。

基準のファイルは、1行に1件、`<テストの ID>  # 理由` の形で書きます。`#` で始まる行は説明です。

## 3. 既知の不一致（基準）

| 組み合わせ | 実行したテスト | 不一致 | 内容 |
|---|---|---|---|
| ubuntu-apache | 4987 | 0 | なし |
| ubuntu-nginx | 4987 | 1 | `920100-4` |
| almalinux9-apache | 4987 | 0 | なし |
| amazonlinux2023-apache | 4987 | 0 | なし |

### 920100-4（ubuntu-nginx）

`CONNECT 1.2.3.4:80 HTTP/1.1` の要求に対して、Ubuntu 24.04 の nginx は CRS より前に 400 で拒否します。元のテストは 200 を、公式の既知の差分の定義は 405（nginx 1.30.3 以降の動作）を期待しています。nginx 本体の版の違いによるもので、ModSecurity と CRS の動作の問題ではありません。

この一覧は、依頼者の確認（H-9）を経て基準とします。
