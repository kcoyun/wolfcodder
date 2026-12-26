# CLAUDE.md — WolfCodder devir notu

Bu dosya, projeyi devralan bir sonraki ajan içindir. Önce tamamını oku.

## 1. Amaç

Kullanıcı (Türkçe konuşuyor), **opencode** projesini temel alıp adı **WolfCodder** olan, Claude Code ve Codex CLI benzeri bir kodlama aracı istiyor.

Kullanıcının açık istekleri:

- Claude Code ve Codex'te olup opencode'da **olmayan** özellikler eklenecek (bkz. bölüm 6).
- **Her adımda "neden" öğret:** mimari kararlar, kod yapısı, riskler. Kısa ve net anlat.
- **Hata yapma.** "Çalıştı sanıyorum" yetmez; derleyici/testle kanıtla.
- Ürün adı: **WolfCodder**.
- Dil: Türkçe cevap ver. Kod, komut ve dosya adları İngilizce kalır.

## 2. Kaynak ve durum

- Upstream: `https://github.com/anomalyco/opencode.git` (MIT). Kullanıcının ilk zip'i (OpenCore) yanlış projeydi; yoksay.
- TypeScript, **Bun**, **Effect-TS** monorepo. Çalışma dalı `wolfcodder`.
- **Adım 1 bitti:** `@opencode/*` → `@wolfcodder/*`.
- **Adım 2 bitti:** `.wolfcodder` (yoksa `.opencode`), `WOLFCODDER_*` env takma adı, `WOLFCODDER.md`, komut adı, ekran metinleri, kendini güncelleme kapalı.

**Değiştirilmeyenler (değiştirirsen kurulum/dağıtım kırılır):** `@opencode/pty*`, `@opencode/cli-*`, `@opencode/browse`, `@opencode/claude-agent`, `opencode.ai` URL'leri, sağlayıcı kimliği `opencode` ve plan adları ("OpenCode Zen/Go").

Bilerek bırakılan "OpenCode" metinleri: `services/updater.ts` (güncelleyici `disabledLayer` ile kapalı), storybook'taki upstream sürüm notları. `packages/desktop` henüz hiç değiştirilmedi.

### Test durumu (Adım 2 sonrası)

- Tip kontrolü (8 paket): 0 hata.
- schema, util, protocol, tui (düzeltilen parçalar), cli (8 parça, `--parallel` olmadan): 0 hata.
- core: 9046 geçti, 5 hata. Bu 5'i `7b67cad2` (Adım 2 öncesi) üzerinde de var: 2 flock (kilit izni), 2 git trees, 1 artifact yorum izleme.
- client: 1 hata, tabanda da 1 hata (adları karşılaştırılmadı). server: 3 OAuth portu hatası, tabanda da var.
- Windows x64 exe derlendi; **Windows'ta çalıştırılmadı**. Aynı koddan Linux binary'de `--version`, `--help`, `debug paths`, `serve` denendi.
- Web arayüzü exe'ye gömülmedi (`--skip-web-ui`).

## 3. Ortam kısıtları (önemli, vakit kaybettirir)

- Sandbox: **4 GB RAM, 1 CPU**. Konteyner **sıfırlanabilir**: `/home/claude` kaybolur (bir kez oldu, commit gitti). Her adımın sonunda `git archive` ile `/mnt/user-data/outputs/` altına arşiv çıkar ve `present_files` ile sun.
- Bash çağrısı 300 sn'de kesilir. Uzun işleri bölümlere ayır.
- Ağ: yalnızca github.com, registry.npmjs.org vb. izinli.
- Bun: `npm i -g bun@1.4.4` (projenin istediği sürüm). Kurulum: `bun install --ignore-scripts` (~20 sn).
- **Standart `tsc` bellek yetmeyip SIGKILL (exit 137) ile ölür.** Bunun yerine projenin native derleyicisini kullan:

```bash
cd packages/core
../../node_modules/@typescript/native/bin/tsc -b tsconfig.json   # önce core (.ts-dist üretir)
cd ../cli && ../../node_modules/@typescript/native/bin/tsc -b tsconfig.json
```

- **`-p ... --noEmit` yerine `-b` kullan.** Proje referanslı yapıda; `-b` olmadan `TS6305 ... has not been built` ve yüzlerce zincirleme sahte hata çıkar (ilk denemede bu yüzden `server` 1688 hata gösterdi, gerçek hata 0'dı). Sıra: schema → util → core → diğerleri.

### Test ve derleme

- Testleri paket dizininde koş; core/cli/tui'yi dosya listesini 8'e bölerek koş (300 sn sınırı). `bun.lock` değişirse geri al.
- Derleme: `bun install --frozen-lockfile --ignore-scripts --os=linux --os=win32 --cpu=x64`, sonra `packages/cli` içinde
  `OPENCODE_CHANNEL=latest OPENCODE_VERSION=2.6.7 OPENCODE_TARGET=windows-x64 bun run script/build.ts --skip-web-ui --skip-install`.
  `--skip-install` **şart**: betik yoksa bütün platformları indirip diski dolduruyor (ENOSPC) ve `bun.lock`'u değiştiriyor.
- Zip: `zip -ry` kullan (sembolik bağlar korunsun), `node_modules` hariç.

## 4. Mimari özeti

Bağımlılık yönü tek yönlü (AGENTS.md'de de yazıyor): `schema` (tipler) → `core` (agent döngüsü, tool'lar, izinler, oturum, MCP, snapshot) → `protocol/server` (HTTP API) → `client/sdk` → `cli/tui`. Üst katman alt katmanı import eder, tersi olmaz. Yeni özelliği mümkünse `core`'da yaz, `cli/tui` sadece sunum olsun.

## 5. Adım 2 planı (sıradaki iş): kullanıcıya görünen adlandırma

Ekran hâlâ "opencode" diyor. Kullanıcı şu **iki öneriyi onayladı**:

1. **Geriye uyumluluk:** önce `.wolfcodder`, bulunamazsa `.opencode`'a düş. Mevcut ayarlar kaybolmasın.
2. **`opencode.ai` altındaki servis ve şema adreslerini olduğu gibi bırak.**

Keşfedilen merkezi noktalar (4.000 yeri değil, bunları değiştir):

- **Global dizinler:** `packages/util/src/global.ts` içinde `const app = "opencode"`. Config/data (oturum DB'si)/log/cache yolları buradan türüyor. Değiştirince `packages/util/test/global.test.ts` beklentilerini de güncelle. Not: bu, eski opencode verisini otomatik taşımaz. Kullanıcıya söyle, otomatik göç yazma.
- **Proje config keşfi:** `packages/core/src/config/discovery.ts` (~satır 55-175). Aday klasörler `.claude, .agents, .opencode`; liste `.toReversed()` ile işleniyor, yani **sonra gelen daha yüksek öncelikli**. `.wolfcodder`'ı `.opencode`'dan **sonra** ekle. Ayrıca `basename === ".opencode"` süzgeçlerini (direct/project) yeni listeye genelle. Başka `.opencode` kullanımları: `tui/config-directories.ts`, plugin keşfi, `plan.ts`; hepsini `grep -rn '"\.opencode"' packages/*/src` ile bul.
- **Env değişkenleri:** `OPENCODE_*` 238 dosyada okunuyor. Dosya dosya değiştirme. Çok erken çalışan küçük bir shim yaz (`packages/cli/src/index.ts`'in **ilk import'u** olsun): `WOLFCODDER_X` tanımlıysa ve `OPENCODE_X` yoksa kopyala. (Bu dosyaya ve `cli/src/env.ts`'e bakmaya başlamıştım ama **henüz okumadım/değiştirmedim**; önce oku.) `OPENCODE_TEST_HOME` gibi değişkenler lazy okunuyor mu kontrol et.
- **Komut/binary:** `packages/cli/bin/*.cjs` ve `package.json` içindeki `bin`. `wolfcodder` ekle; eski adı takma ad olarak bırakmak serbest.
- **Ekran metinleri:** "OpenCode" geçen ~32.000 yerin çoğu doküman, sağlayıcı adı ("OpenCode Zen") veya fixture. Sadece kullanıcıya görünen CLI/TUI/help metinlerini hedefle (`packages/cli`, `packages/tui`); doğrulanmamış toplu `sed` yapma.
- `WOLFCODDER.md` proje bellek dosyası: opencode zaten `AGENTS.md` ve `CLAUDE.md` okuyor; `WOLFCODDER.md`'yi aynı mekanizmaya ekle.

Her alt adımdan sonra: `bun install --ignore-scripts`, bölüm 3'teki `tsc -b` zinciri, `bun run src/index.ts --version`, sonra commit + arşiv.

## 6. Boşluk analizi (adım 3): dürüst durum

Kullanıcıya "hepsini ekleyeceğim" denmişti, ama keşif şunu gösterdi: bu sürüm (2.x) şunlara **zaten sahip**: hooks, skills, plan modu, izin sistemi, snapshot/geri alma, MCP, worktree, compaction, `AGENTS.md`/`CLAUDE.md` okuma, `--auto` modu, `run` (headless), `.claude` ve `.agents` klasör uyumluluğu. Dosya-sayısı taramasıyla çıkarıldı, **işlevsel olarak derinlemesine karşılaştırılmadı**.

Yapılacak: Claude Code ve Codex'in özellik listesini gerçekten çıkar, opencode kodunu okuyarak her maddeyi doğrula ve **gerçek eksikleri** listele; kullanıcıya göstermeden kodlama. Olası adaylar (hepsi doğrulanmalı): Codex tarzı onay modları (suggest / auto-edit / full-auto) ve sandbox, plan modu derinliği, checkpoint UX'i, hook olay kapsamı. Uydurma özellik listesi sunma.

## 5. Hermes / OpenClaw karşılaştırması (anahtar kelime taraması + dosya başlıkları; çalıştırılarak denenmedi)

**Zaten var:** `automation` (cron/zamanlayıcı, varsayılan açık), goal döngüsü, subagent, websearch, tarayıcı eklentisi, görsel/video üretimi, MCP, ACP, HTTP API.
**Var ama deneysel bayrakla (sürüm derlemesinde kapalı):** `home_memory` (kalıcı bellek + kendi skill'ini yazma + günlük bakım), `sqlite_fts` (oturum arama), `machines`. Bkz. `packages/schema/src/config/flag.ts`.
**Bulunamadı:** mesajlaşma ağ geçidi (Telegram/WhatsApp/Discord), Docker/SSH/Modal çalıştırma ortamı, gelen webhook, `SOUL.md`, ayrı profiller, model yedek zinciri / anahtar havuzu, bağımsız TTS.

Kullanıcı hangisini isteyeceğini **henüz seçmedi**. Seçmeden kodlama.

## 6. Diğer açık işler

- Claude Code / Codex karşılaştırması yapılmadı.
- `packages/desktop`: Rust 1.99.1 istiyor; sandbox'ta yok (apt en fazla 1.97, static.rust-lang.org kapalı; conda-forge denenmedi). Adı hâlâ OpenCode. `packages/desktop/AGENTS.md`: test eklemek yasak.
- Windows'ta exe henüz denenmedi.

## 7. Çalışma kuralları

- Küçük adım → derle/test et → commit → arşivle → kullanıcıya "neden böyle" ile anlat.
- Toplu regex değişikliğinden önce **etki kümesini sınıflandır** (hangi geçişler dış servis, hangisi yayınlanmış paket, hangisi fixture). Bu projede ilk denemede `@opencode/pty` yanlışlıkla değişti ve kurulum 404 verdi; derleyici/installer yakalayana kadar bekleme, önce sınıflandır.
- Doğrulanmamış şeyi "yapıldı" diye raporlama. Yapılmayanı ve test edilmeyeni açıkça söyle.
- Kullanıcıya isteği dışında özellik ekleme; emin olmadığın tasarım kararında kısa ve tek soru sor.

## 8. Oturum notu — 2026-12-26

### Kullanıcının kalıcı istekleri
- WolfCodder bağımsız bir program olacak (opencode eklentisi değil). Zaten öyle: fork.
- Görünür bir API key bölümü.
- opencode'da çalışan her şey WolfCodder'da da çalışmalı.
- Hermes ve OpenClaw'dan (GitHub) parçalar alınarak tam bir AI kod ajanı.
- **Her sohbet sonunda CLAUDE.md güncellenip commit atılacak**, başka bir YZ devam edebilsin.

### Bu oturumda yapılan
- `/apikey` takma adı (`/connect` ile aynı ekran), komut başlığına "(API key)".
- Oturum yan panelinin altına tıklanabilir "API key /apikey" satırı.

### Doğrulama durumu
- Yalnızca iki dosyanın **sözdizimi** kontrol edildi (TypeScript transpileModule).
- Tip kontrolü, test, derleme, çalıştırma **yapılmadı**: ortamda ağ kapalı, bun ve node_modules yok.
  İlk iş: `bun install --ignore-scripts`, bölüm 3'teki `tsc -b`, `packages/tui` testleri, TUI'de `/apikey` denemesi.

### Açık işler
- Hermes/OpenClaw kodu **alınmadı** (github.com erişilemedi). Alınırken önce lisansı kontrol et, kaynağı belirt.
- `home_memory` ve `sqlite_fts` kodda var, sürüm derlemesinde kapalı. Açmak için
  `WOLFCODDER_FLAGS=home_memory,sqlite_fts`. `home_memory` günlük bakım oturumu çalıştırır (API harcar),
  bu yüzden kullanıcı onayı olmadan varsayılan açma.
- Gap listesindeki diğerleri (bölüm 5): mesajlaşma ağ geçidi, Docker/SSH ortamı, webhook, SOUL.md, profiller,
  model yedek zinciri / anahtar havuzu.
- Desktop derlenmedi/adlandırılmadı; web arayüzü exe'ye gömülü değil; Windows exe denenmedi.

### 2026-12-26, ikinci tur
- Varsayılan tema (`packages/tui/src/theme/assets/v2/opencode.json`) kırmızı: accent/interactive hue `red`,
  kenarlık ve bazı syntax/markdown renkleri. Tema adı `opencode` olarak kaldı.
- `baslat.bat` / `baslat.sh`: bağımlılıkları kurup TUI'yi verilen klasörde açar.
- Alt ajanlar için ayrı key mimarisi **gerekmiyor**: `core/src/tool/plugin/subagent.ts` modeli
  `override ?? agent.model ?? inherited` ile seçiyor; key sağlayıcı bağlantısından gelir.
- Doğrulama: JSON parse ve `sh -n` geçti. TUI, tema, betikler (özellikle .bat) ve alt ajan akışı
  **çalıştırılmadı** (ağ kapalı, bun yok). Tema testleri de koşulmadı.

### 2026-12-26, üçüncü tur (doğrulanmış)
- adim4 zip'inin `.git` paketi **bozuktu**; dosyalar sağlam depoya "import adim4" commit'iyle aktarıldı. Zip verirken
  mutlaka açıp `git fsck` ile doğrula.
- Kırmızı tema önceki turda çalışmıyordu: açılış rengi `categorical` sırasından gelir. Artık `red` ilk sırada,
  logonun sol yarısı `hue.accent[400]`. Ekran görüntüsüyle doğrulandı.
- OpenCode uyumluluğu: `@opencode/ai/...` sağlayıcı adları ve `@opencode/plugin` importları çalışıyor (testli).
- Servis portu OpenCode'dan ayrıldı: 0xC1DE (Windows 0x71DE). İkili adı `wolfcodder`.
- Uçtan uca doğrulama: derlenmiş Linux programı sahte OpenAI uyumlu sunucuyla dosya yazdı, komut çalıştırdı.
  **Gerçek bir model sağlayıcısıyla ve Windows'ta denenmedi.**
- Testler: tsc 0 hata; cli 60/60 dosya geçti; tui: son tam koşu + düzeltilen `presentation.test.ts`.
  core'da bu turda yalnızca sağlayıcı testleri koşuldu (856 geçti, 1 eski hata).
- Not: veritabanı ve log dosyası adı hâlâ `opencode.db` / `opencode.log` (klasörler ayrı olduğu için çakışmaz).
- Süreç kapatırken `pkill -x wolfcodder` kullan; `pkill -f` kabuğun kendisini de öldürür.
