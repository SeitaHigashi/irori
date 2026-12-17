# Changelog

## [0.12.0](https://github.com/SeitaHigashi/irori/compare/v0.11.0...v0.12.0) (2026-12-17)


### Features

* **audio:** ワンクリックでミュート、右の島ホバーで Control Center を開く ([dc303f3](https://github.com/SeitaHigashi/irori/commit/dc303f390959ccbf5958e364bdf7851be7d31ca6))
* **bar:** ホバーで開く設定をパネルごとのボタンにする ([7abe7bc](https://github.com/SeitaHigashi/irori/commit/7abe7bca7c6f9139f81623eccaf72dc574857c1e))
* **bar:** 展開パネルに二段階のピンとホバーで開く設定を追加 ([28658d5](https://github.com/SeitaHigashi/irori/commit/28658d5613c240ffb53a5e9d3db82e84af536b18))


### Bug Fixes

* **bar:** ホバー開き用のボタン追跡を All panels のときだけにして held の binding loop を避ける ([edc2e48](https://github.com/SeitaHigashi/irori/commit/edc2e482a8f35c9d693b639241594349db71460f))

## [0.11.0](https://github.com/SeitaHigashi/irori/compare/v0.10.0...v0.11.0) (2026-12-17)


### Features

* **share:** 画面共有のピッカーを irori で出す ([c528526](https://github.com/SeitaHigashi/irori/commit/c5285260dec2a7856c683676ac1c889077b143d7))


### Bug Fixes

* **cast:** 接続直後に「接続できませんでした」になる問題を直す ([adaf6a9](https://github.com/SeitaHigashi/irori/commit/adaf6a9ca09ffd731d2b8e049b9fe0291a1d8af9))
* **share:** 選択をタブごとにし、アイコンがないときは汎用の記号を出す ([40755f5](https://github.com/SeitaHigashi/irori/commit/40755f5c543e8329ebd107630daf1f7e0219f410))

## [0.10.0](https://github.com/SeitaHigashi/irori/compare/v0.9.0...v0.10.0) (2026-12-17)


### Features

* **cast:** 受信機の一覧と接続を irori の Cast ページに持たせる ([6861e1e](https://github.com/SeitaHigashi/irori/commit/6861e1eef100157d796b6be0422a48476ad3206f))


### Bug Fixes

* **cast:** Cast ページを閉じたとき busctl monitor が残らないようにする ([6f852b4](https://github.com/SeitaHigashi/irori/commit/6f852b488501f26878f56f4a10f419afe92e835e))
* **cast:** irori が再起動しても busctl monitor が残らないようにする ([dd780f5](https://github.com/SeitaHigashi/irori/commit/dd780f5fa50d1835e77a94d40f26b94901702213))
* **cast:** irori が再起動しても GND デーモンが残らないようにする ([98fd3b8](https://github.com/SeitaHigashi/irori/commit/98fd3b8c5840372bed4e0b74ce917d5124e7e876))
* **cast:** 古い GND デーモンをバス名の持ち主の PID で止める ([3b69479](https://github.com/SeitaHigashi/irori/commit/3b69479555114ace810b20ad580cf99275fbec28))

## [0.9.0](https://github.com/SeitaHigashi/irori/compare/v0.8.0...v0.9.0) (2026-12-17)


### Features

* **audio:** 出力先・入力先を Control Center の Sound ページで切り替える ([ba32d99](https://github.com/SeitaHigashi/irori/commit/ba32d99ebb831eddd9d6bded12a4021b0dce0450))


### Bug Fixes

* **settings:** 設定の行が長いときスクロールできるようにする ([5c4c69b](https://github.com/SeitaHigashi/irori/commit/5c4c69b31f0f5f529aa71dad3791403408a04fa4))

## [0.8.0](https://github.com/SeitaHigashi/irori/compare/v0.7.0...v0.8.0) (2026-12-17)


### Features

* **plugins:** irori.calendar_events と irori.notifications を足す ([5169d41](https://github.com/SeitaHigashi/irori/commit/5169d41fc6bbf3497637a2c223930f5cc3dcd358))
* **plugins:** irori.windows に monitor を足し、アクティブな窓も同じツールで答える ([eb8e046](https://github.com/SeitaHigashi/irori/commit/eb8e0466e8c8723b7726b3335d86dbdeb63736f1))

## [0.7.0](https://github.com/SeitaHigashi/irori/compare/v0.6.0...v0.7.0) (2026-12-17)


### Features

* **launcher:** irori の設定のページと項目をランチャーの検索結果に出し、選ぶと設定をそのページで開く ([e6a9a11](https://github.com/SeitaHigashi/irori/commit/e6a9a119675750d1f2d221b2d5b7b202e7f6c60f))
* **plugins:** AI ツールを MCP サーバーとしてソケットに出せるようにする ([03b5f48](https://github.com/SeitaHigashi/irori/commit/03b5f483e82900785bb132bacc4e09c41626e5af))
* **plugins:** AI 向けツールのレジストリを足し、プラグインと本体が定義したツールを一覧・呼び出しできるようにする ([424eebd](https://github.com/SeitaHigashi/irori/commit/424eebd23b7571dd58e4496c323e00d07328eca8))


### Bug Fixes

* **plugins:** ツール確認カードが中央の島と重なる問題を直す ([f089d08](https://github.com/SeitaHigashi/irori/commit/f089d0827b8cbb1bd28a884ca07f8139b559e53e))
* **plugins:** プラグインのツールが同期で答えても結果を取りこぼさないようにする ([217027b](https://github.com/SeitaHigashi/irori/commit/217027be8dd374fe01a66d5b8d1ed5980aaecc98))

## [0.6.0](https://github.com/SeitaHigashi/irori/compare/v0.5.0...v0.6.0) (2026-12-17)


### Features

* **launcher:** かなごとに Mozc の打ち方を全部持ち、co/ko や la/xa も拾う ([7e11124](https://github.com/SeitaHigashi/irori/commit/7e111240dd895d09aa04c0ba1a5f840c6fc4e913))
* **plugins:** プラグインのタイルが label で名前を変え、shown: false で隠れられるようにする ([9718a56](https://github.com/SeitaHigashi/irori/commit/9718a56c6a022203cafa1fcf34a3413eac65e261))

## [0.5.0](https://github.com/SeitaHigashi/irori/compare/v0.4.0...v0.5.0) (2026-12-17)


### Features

* **launcher:** IME オンのかな入力もローマ字に戻して検索する ([fd2ba29](https://github.com/SeitaHigashi/irori/commit/fd2ba299462a6ca9f5e60e8df701ce3837bb3710))
* **nix:** programs.irori.enable で irori をユーザーサービスとして起動する ([ea35bb1](https://github.com/SeitaHigashi/irori/commit/ea35bb10f4a02fbd44672b7e936b366071ee5fc8))

## [0.4.0](https://github.com/SeitaHigashi/irori/compare/v0.3.1...v0.4.0) (2026-12-15)


### Features

* **wallpaper:** setting to hide wallpaper file names in the picker ([8321dfb](https://github.com/SeitaHigashi/irori/commit/8321dfb9a42253661004b6c7a4370acb515a1cd0))

## [0.3.1](https://github.com/SeitaHigashi/irori/compare/v0.3.0...v0.3.1) (2026-12-15)


### Bug Fixes

* **bar:** close the 1px gap under the left island at fractional scale ([f2162be](https://github.com/SeitaHigashi/irori/commit/f2162beeb37e4f2170545acf64ce213e3ed4fdfe))
* **bar:** fill the left edge with a shifted fillet instead of a strip ([b89bc98](https://github.com/SeitaHigashi/irori/commit/b89bc98332672002aa023212d020139cd5b5d2c4))

## [0.3.0](https://github.com/SeitaHigashi/irori/compare/v0.2.0...v0.3.0) (2026-12-15)


### Features

* **bar:** hide an island while another island's open panel covers it ([dc96bc6](https://github.com/SeitaHigashi/irori/commit/dc96bc6956e852e4cb40f3894557605e2f507760))
* **notifications:** copy button on notification cards and the toast ([b2caa6b](https://github.com/SeitaHigashi/irori/commit/b2caa6bec18363ad568458225d815edaf6aa0d42))


### Bug Fixes

* judge island visibility by the open special workspace ([8a3cb3b](https://github.com/SeitaHigashi/irori/commit/8a3cb3bdcd2867c7985b7306c837d2c8c7ddf18c))
* **notifications:** keep a body-less card at its old height ([53a2a61](https://github.com/SeitaHigashi/irori/commit/53a2a61ba4d4b8f5b197ca6658cb3e8cb3201039))
* **settings:** list the right island bottom-up in Settings &gt; Islands when edge islands are vertical ([a2a0443](https://github.com/SeitaHigashi/irori/commit/a2a0443fb0aff016e75f9819c1a7dd8408cfffad))
* **vm:** show the clear area around the islands instead of black ([b75150a](https://github.com/SeitaHigashi/irori/commit/b75150a91bf3223e01a9a84cc48e520d5e224586))

## [0.2.0](https://github.com/SeitaHigashi/irori/compare/v0.1.0...v0.2.0) (2026-12-14)


### ⚠ BREAKING CHANGES

* Hyprland 0.57（Lua 設定）専用にし、開発 VM も 0.57 に ([#43](https://github.com/SeitaHigashi/irori/issues/43))

### Features

* Hyprland 0.57（Lua 設定）専用にし、開発 VM も 0.57 に ([#43](https://github.com/SeitaHigashi/irori/issues/43)) ([113f253](https://github.com/SeitaHigashi/irori/commit/113f253955ea99d890a1310c5820c050269eaf0e))
* **islands:** 区切り線を Now playing の作り付けからユーザーが追加する要素に ([#44](https://github.com/SeitaHigashi/irori/issues/44)) ([113f253](https://github.com/SeitaHigashi/irori/commit/113f253955ea99d890a1310c5820c050269eaf0e))
