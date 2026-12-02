# Elm Slot Machine

関数型言語 **Elm**（The Elm Architecture）を用いて構築した、ドラムロール型のスロットマシンWebアプリケーションです。  
ブラウザの `localStorage` と Elm の `Ports` を連携させることで、コイン残高やBET設定を永続化しています。ビルドした静的ファイルは GitHub Pages などの静的ホスティングで公開しています。

## 主な機能・仕様

- **ドラムロール操作**: 3つのリールが回転し、`STOP` ボタン押下時に乱数で絵柄を確定します。回転中の不正な状態遷移（二重スピンや回転中のBET変更など）を型とガード条件で防いでいます。
- **役・配当システム**: 1〜20枚のスライダーで投入コイン（BET）を設定でき、揃った役（7・BAR・ベル・レモン・チェリー）とBET数に応じた配当を計算します。
- **5分ごとのコイン自動回復**: `Time.every`（Subscription）を利用し、5分（300,000ミリ秒）ごとに所持コインを1枚追加します。
- **LocalStorageによる永続化**: `Ports` と JSON Encoder / Decoder を介して `coins` と `bet` を保存・復元します。保存データが破損していた場合もデコーダで安全にフォールバックします。

## 技術スタック

- **Language:** Elm 0.19
- **Packages:** `elm/browser`, `elm/html`, `elm/json`, `elm/random`, `elm/time`
- **Persistence:** Browser `localStorage`（via Elm `Ports`）
- **Hosting:** GitHub Pages（静的ファイル配信）

## セットアップとビルド方法

依存パッケージをインストールしたうえで、Elmコンパイラを使ってビルドします。

### 1. パッケージのインストール

```bash
elm init
elm install elm/random
elm install elm/time
elm install elm/json
```

### 2. ビルド（公開用出力）

GitHub Pages の docs/ フォルダ公開を想定した出力例です（index.html 側の `<script src="...">` パスに合わせて調整してください）。

```Bash
elm make src/Main.elm --optimize --output=docs/main.js
```

## ディレクトリ構成

- `src/Main.elm` - Model / Update / View / Subscriptions および Port定義を含むメインコード
- `index.html` - Elmアプリの mounts と localStorage 連携スクリプトを記述したエントリポイント
- `docs/` - GitHub Pages 公開用のビルド
- `elm.json` - Elmのバージョンと依存パッケージを管理する設定ファイル

---

## テスト

`elm-test` を使用して、コアロジック（`src/SlotLogic.elm`）の状態遷移や役判定をユニットテストしています。

### テストの実行方法

```bash
# 初回のみテスト環境を初期化する場合
npx elm-test init

# テストの実行
npx elm-test
```

### テストで確認している内容（`tests/SlotLogicTest.elm`）

- BET変更（`ChangeBet`）: 1〜20の範囲内の値反映と、範囲外（0以下・21以上）のクランプ処理
- スピン開始（`Spin`）: コイン減算、3リールの回転状態移行、コイン不足時のスピン抑止、回転中の再スピン抑止
- アニメーション・リール停止（`TickAnimation` / `StopReel`）: 回転中リールのみの絵柄進行、全リール停止前の配当未加算、全リール停止時の配当反映
- 役判定と配当倍率（`evaluateWin`）: 7（×50）・BAR（×20）・ベル（×10）・レモン（×5）・チェリー（個数×2）・ハズレ（0）の計算とメッセージ
- コイン回復・JSONデコーダ（`RecoverCoin` / `modelDecoder`）: 時間経過によるコイン+1、保存データの正常復元、範囲外BETの補正、不正JSONのエラー検出
