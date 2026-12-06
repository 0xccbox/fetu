const I18N = {
  en: {
    navDownload: "Download",
    navFeatures: "Features",
    heroTitle: "Adaptive VPN client built for zero leaks and zero-drop stability.",
    heroSub: "Open-source client for Android, Android TV & Windows. No hardcoded servers—connect via any subscription link with real blackhole TUN & Windows WFP Kill Switch, 35+ encrypted DNS presets, Captive Portal awareness, and automatic protocol failover.",
    ctaAndroid: "Download Android APK",
    ctaWindows: "Download Windows (.exe)",
    ctaAllReleases: "All Releases & SHA-256",
    downloadHeading: "Official Downloads",
    downloadSub: "Signed releases and SHA-256 verification files come directly from GitHub Releases.",
    dlAndroidTitle: "Android & Android TV",
    dlAndroidDesc: "Obfuscated arm64-v8a APK with 16 KB page alignment, blackhole TUN Kill Switch, and TV QR sync.",
    dlWinSetupTitle: "Windows Installer (.exe)",
    dlWinSetupDesc: "Recommended Inno Setup installer including fetu.exe, sing-box.exe core, and privileged WFP service scripts.",
    dlWinZipTitle: "Windows Portable (.zip)",
    dlWinZipDesc: "No-install archive bundling the UI, sing-box core, and Go system service. Extract all files and run fetu.exe.",
    storesTitle: "Get updates via Komi Store & Obtainium",
    storesDesc: "Add the GitHub repository URL in Obtainium or search 0xccbox/fetu in Komi Store (GitHub Store) for automatic APK updates.",
    copyBtn: "Copy URL",
    copiedBtn: "Copied",
    featuresHeading: "Engineering Highlights",
    f1Title: "Real Kill Switch & WebRTC Guard",
    f1Desc: "Holds traffic in blackhole TUN (0.0.0.0/0, ::/0) on Android and dynamic WFP filters inside Go service on Windows, plus WebRTC/STUN blocking.",
    f2Title: "35+ DNS Presets & Fallback",
    f2Desc: "Dual DoH/DoT/DoQ failover (evaluate/respond), encrypted tunnel-resolver, AdGuard DNS KB catalog, NextDNS, and explicit priority over subscription DNS.",
    f3Title: "Captive Portal Intelligence",
    f3Desc: "Detects Wi-Fi login portals during roaming, auto-pauses cleanly or prompts 1-tap consent when Kill Switch is active, then restores protection.",
    f4Title: "Zero-Drop Failover",
    f4Desc: "Pauses probes offline, tests physical networks outside TUN, and switches AnyTLS, Hysteria 2, VLESS Reality, NaiveProxy, TUIC & Shadowsocks live.",
    f5Title: "Binary .srs Split Tunneling",
    f5Desc: "3-layer routing with LAN auto-bypass, atomic ETag/SHA-256 .srs cache, memory limits, and Last-Known-Good fallback.",
    f6Title: "Clean, Intuitive UI + Android TV",
    f6Desc: "Calm minimal Simple mode for everyday use, deep telemetry for engineers, encrypted QR sharing to Android TV, and zero user IP/DNS logging."
  },
  ru: {
    navDownload: "Скачать",
    navFeatures: "Возможности",
    heroTitle: "Адаптивный VPN-клиент без утечек и разрывов соединения.",
    heroSub: "Открытый клиент для Android, Android TV и Windows. Никаких зашитых серверов — подключайтесь по своей подписке с реальным Kill Switch (blackhole TUN и Windows WFP), каталогом из 35+ шифрованных DNS, поддержкой Captive Portal и автоматическим failover протоколов.",
    ctaAndroid: "Скачать APK для Android",
    ctaWindows: "Скачать для Windows (.exe)",
    ctaAllReleases: "Все релизы и SHA-256",
    downloadHeading: "Официальные сборки",
    downloadSub: "Подписанные релизы и контрольные суммы SHA-256 загружаются напрямую с GitHub Releases.",
    dlAndroidTitle: "Android и Android TV",
    dlAndroidDesc: "Обфусцированный arm64-v8a APK с 16 KB выравниванием, blackhole TUN Kill Switch и переносом подписки на ТВ по QR.",
    dlWinSetupTitle: "Установщик Windows (.exe)",
    dlWinSetupDesc: "Рекомендуемый мастер установки Inno Setup с fetu.exe, ядром sing-box.exe и скриптами системной WFP-службы.",
    dlWinZipTitle: "Portable для Windows (.zip)",
    dlWinZipDesc: "Переносной архив без установки: интерфейс, ядро sing-box и Go-служба. Распакуйте целиком и запустите fetu.exe.",
    storesTitle: "Обновления через Komi Store и Obtainium",
    storesDesc: "Укажите ссылку на репозиторий в Obtainium или найдите 0xccbox/fetu в Komi Store (GitHub Store) для автообновлений APK.",
    copyBtn: "Копировать URL",
    copiedBtn: "Скопировано",
    featuresHeading: "Ключевые технологии",
    f1Title: "Реальный Kill Switch и WebRTC",
    f1Desc: "Удержание через blackhole TUN (0.0.0.0/0, ::/0) на Android и динамические WFP-фильтры в Go-службе Windows, плюс блокировка STUN/WebRTC.",
    f2Title: "35+ DNS и резервирование",
    f2Desc: "Двойной DoH/DoT/DoQ failover (evaluate/respond), шифрованный tunnel-resolver, каталог AdGuard DNS KB, NextDNS и приоритет над DNS подписки.",
    f3Title: "Умный Captive Portal",
    f3Desc: "Определяет Wi-Fi с авторизацией при смене сети, ставит VPN на паузу (или просит подтверждение при Kill Switch) и возвращает защиту после входа.",
    f4Title: "Zero-Drop Failover",
    f4Desc: "Ставит проверки на паузу в метро/офлайне, зондирует физический канал в обход TUN и переключает AnyTLS, Hysteria 2, VLESS Reality, NaiveProxy, TUIC и Shadowsocks без обрыва.",
    f5Title: "Раздельное туннелирование .srs",
    f5Desc: "Трёхслойная маршрутизация, автообход домашней сети LAN, атомарный кэш .srs с SHA-256 и фолбэком Last-Known-Good.",
    f6Title: "Спокойный, понятный UI и Android TV",
    f6Desc: "Чистый Простой режим без жаргона, детальная телеметрия для инженеров, шифрованный QR для Android TV и ноль логов IP/DNS."
  }
};

let currentLang = (navigator.language || "").toLowerCase().startsWith("ru") ? "ru" : "en";

function applyLang(lang) {
  currentLang = lang;
  document.documentElement.lang = lang;
  const dict = I18N[lang];
  document.querySelectorAll("[data-i18n]").forEach((el) => {
    const key = el.getAttribute("data-i18n");
    if (dict[key]) el.textContent = dict[key];
  });
}

document.getElementById("langToggle").addEventListener("click", () => {
  applyLang(currentLang === "en" ? "ru" : "en");
});

document.getElementById("copyRepoBtn").addEventListener("click", async () => {
  const btn = document.getElementById("copyRepoBtn");
  const text = document.getElementById("repoUrlCode").textContent.trim();
  try {
    await navigator.clipboard.writeText(text);
    btn.textContent = I18N[currentLang].copiedBtn;
    setTimeout(() => { btn.textContent = I18N[currentLang].copyBtn; }, 1600);
  } catch (_) {}
});

async function syncLatestRelease() {
  try {
    const res = await fetch("https://api.github.com/repos/0xccbox/fetu/releases/latest");
    if (!res.ok) return;
    const rel = await res.json();
    if (!rel || !Array.isArray(rel.assets)) return;
    const tag = rel.tag_name || "v1.0.2";
    document.getElementById("releaseBadge").textContent = `${tag} · sing-box 1.14.7`;

    const apk = rel.assets.find((a) => a.name.endsWith(".apk"));
    const setupExe = rel.assets.find((a) => a.name.endsWith("-setup.exe"));
    const winZip = rel.assets.find((a) => a.name.endsWith("-windows-x64.zip"));

    if (apk) {
      document.getElementById("apkBtn").href = apk.browser_download_url;
      const link = document.getElementById("apkCardLink");
      link.href = apk.browser_download_url;
      link.textContent = `${apk.name} →`;
    }
    if (setupExe) {
      document.getElementById("winExeBtn").href = setupExe.browser_download_url;
      const link = document.getElementById("winExeCardLink");
      link.href = setupExe.browser_download_url;
      link.textContent = `${setupExe.name} →`;
    }
    if (winZip) {
      const link = document.getElementById("winZipCardLink");
      link.href = winZip.browser_download_url;
      link.textContent = `${winZip.name} →`;
    }
  } catch (_) {}
}

applyLang(currentLang);
syncLatestRelease();
