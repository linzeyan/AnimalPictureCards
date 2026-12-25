# 動物圖卡

給小小孩的 iPad 動物圖卡：205 種動物，點一下就看到真實照片、聽到叫聲和中英文名字。不連網、沒有廣告、沒有內購。

產品頁：<https://linzeyan.github.io/AnimalPictureCards/>

## 功能

- **滿滿一整面的動物**：205 張只有圖、沒有字的小圖卡，分成農場、野生、海洋、鳥類、蟲蟲、爬蟲兩棲六類，分類按鈕上畫的是該類的動物。
- **點一下就放大**：卡片放大成真實照片，配上中文名字（附注音）和英文名字，同時播放大人選好的聲音。設定裡關掉「點動物時放大顯示」，點一下就只播聲音、不打開卡片。
- **叫聲和七種語言，順序自己排**：中文、English、日本語、Português、Français、Español、한국어，每個語言用國旗和它自己的文字標示。設定裡每一項有眼睛（要不要放在主畫面）和播放開關，可以拖曳排序；預設只顯示叫聲、中文、English，其他語言只唸不顯示。點下一隻動物，上一隻的聲音立刻停。
- **舊 iPad 也能用**：支援 iPadOS 15 以上，因為小小孩手上的常是大人淘汰下來的 iPad。

## 隱私

App 完全不連網：沒有帳號、廣告、分析、追蹤，也沒有任何第三方 SDK。唯一存下的是播放順序與開關，只存在這台 iPad 上。詳見 [PRIVACY.md](PRIVACY.md)。

## 素材來源

- 沒有 emoji 的動物：25 種（海馬、翠鳥、台灣藍鵲…）本 App 自繪，原始檔在 `tools/icons/*.svg`；其餘（台灣黑熊、石虎、黑面琵鷺…）由該動物的照片去背後，以本機模型 Qwen-Image-Edit 重繪（`tools/stylize_icons.py`），作者與授權同照片。
- 圖卡圖示與 App 圖示：Google [Noto Emoji](https://github.com/googlefonts/noto-emoji)，SIL Open Font License 1.1（授權全文隨 App 附在 `Icons/LICENSE`）。
- 動物照片：[Wikimedia Commons](https://commons.wikimedia.org/)，每張都是 CC0、公有領域、CC BY 或 CC BY-SA。
- 叫聲：Wikimedia Commons、[Freesound](https://freesound.org/)、[archive.org](https://archive.org/details/animalsounds1) 等，授權為 CC0、公有領域、CC BY、CC BY-SA 或 Mixkit 免費音效授權（都允許放進上架的 App）。作者、授權與來源逐一記在 `Animals/Resources/credits.json`，App 的「設定 → 照片與聲音來源」也看得到。

## 建置

需要：

- Xcode 27
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)（`make setup`）
- 重新抓圖示、照片、聲音：[uv](https://docs.astral.sh/uv/)、ffmpeg、rsvg-convert；截圖後處理：ImageMagick

`Animals.xcodeproj` 由 `project.yml` 產生、不進版控；所有會建置的 `make` target 都會先跑 `make generate`。

```bash
make run           # 建置、安裝並在模擬器上啟動
make test          # 單元測試
make test-ui       # UI 走查，截圖輸出到 build/ui-shots/named
make icons         # 依 Animals/Resources/animals.json 重新抓圖卡圖示
make media         # 依 tools/media_sources.json 重新抓照片與叫聲
make media-review  # 在瀏覽器裡看每張照片、聽每段叫聲
make icon          # 產生 App 圖示
make device        # Release 建置並用 USB 安裝到 iPad mini 4
make screenshots   # App Store 截圖（13 吋 iPad 橫向）→ screenshots/
make release       # check、archive、匯出可上傳的 .ipa
make help          # 全部 target
```

## 贊助

贊助完全自願，不會解鎖任何功能。除了 Ko-fi，也可以用 [USDT 或 BTC](https://linzeyan.github.io/zh-tw/support/)。

<a href="https://ko-fi.com/C7A32D2NFU"><img height="36" src="https://storage.ko-fi.com/cdn/kofi6.png?v=6" alt="Buy Me a Coffee at ko-fi.com"></a>
