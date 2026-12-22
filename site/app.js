const russian = {
  navDownload: "Скачать",
  navSupport: "Поддержка",
  heroTitle: "Ваш VPN в одно касание",
  intro: "Fetu — бесплатное приложение с открытым кодом для телефона, телевизора и компьютера. Добавьте подписку от своего VPN-провайдера, выберите сервер и подключитесь.",
  android: "Android",
  androidVersion: "Android 7+ · ARM64",
  androidTv: "Android TV и 32-битные ARM — универсальный APK (ARM64 + ARM32)",
  windows: "Windows",
  windowsVersion: "Windows 10 / 11 · 64-бит",
  release: "Последний выпуск",
  portable: "Windows без установки (.zip)",
  preview: "Первый запуск Fetu на Android",
  startTitle: "Как начать",
  stepInstall: "Установите Fetu",
  stepInstallText: "Откройте APK на Android или установщик на Windows. Если скачали ZIP для Windows, распакуйте его целиком перед запуском Fetu.",
  stepAdd: "Добавьте подписку",
  stepAddText: "Вставьте ссылку от своего VPN-провайдера или отсканируйте его QR-код.",
  stepConnect: "Подключитесь",
  stepConnectText: "Нажмите на сервер или доверьте выбор Fetu. Статус подключения виден на главном экране.",
  featureTitle: "Что умеет Fetu",
  featureAuto: "Автоматический выбор сервера",
  featureAutoText: "Fetu проверяет доступность серверов и может переключиться на другое доступное соединение при сбое.",
  featureSafety: "Защита при обрыве VPN",
  featureSafetyText: "Включите защиту при обрыве VPN. Она помогает блокировать трафик, если соединение пропадёт.",
  featureTv: "Подписка на телевизоре по QR-коду",
  featureTvText: "Передайте подписку с Fetu на телефоне на Android TV. Длинную ссылку с пульта вводить не придётся.",
  supportTitle: "Помощь с Fetu",
  supportText: "По вопросам оплаты или доступа к серверам обращайтесь к своему VPN-провайдеру.",
  supportQuestion: "Задать вопрос",
  supportBug: "Сообщить об ошибке",
  source: "Исходный код",
  providers: "Провайдерам",
  privacy: "Конфиденциальность"
};

const downloadPatterns = {
  android: /-android-arm64\.apk$/i,
  androidTv: /-android-tv\.apk$/i,
  windows: /-windows-x64-setup\.exe$/i,
  portable: /-windows-x64\.zip$/i
};
const repositoryUrl = "https://github.com/0xccbox/fetu";
const languageButton = document.getElementById("language");
const releaseLink = document.getElementById("release");
const privacyLink = document.getElementById("privacy");
const previewLink = document.querySelector(".preview-image");
const previewImage = document.querySelector(".preview-image img");
const navigation = document.querySelector(".header-nav");
const downloads = document.querySelector(".downloads");
const englishPreviewAlt = previewImage.alt;
const localizedElements = Array.from(document.querySelectorAll("[data-i18n]"), (element) => ({
  element,
  key: element.dataset.i18n,
  english: element.textContent
}));
let activeLanguage = (navigator.language || "").toLowerCase().startsWith("ru") ? "ru" : "en";
let latestTag;

function renderLanguage() {
  const isRussian = activeLanguage === "ru";
  document.documentElement.lang = activeLanguage;
  for (const { element, key, english } of localizedElements) {
    element.textContent = isRussian ? russian[key] : english;
  }
  if (latestTag) releaseLink.textContent = isRussian ? `Что нового в ${latestTag}` : `What’s new in ${latestTag}`;
  languageButton.textContent = isRussian ? "EN" : "RU";
  languageButton.setAttribute("aria-label", isRussian ? "Switch to English" : "Переключить на русский");
  navigation.setAttribute("aria-label", isRussian ? "Навигация по сайту" : "Main navigation");
  downloads.setAttribute("aria-label", isRussian ? "Загрузки" : "Downloads");
  previewImage.src = isRussian ? "assets/first-launch-ru.png" : "assets/first-launch-en.png";
  previewLink.href = previewImage.src;
  previewImage.alt = isRussian
    ? "Первый запуск Fetu: добавьте первую подписку по ссылке или с телефона по QR-коду"
    : englishPreviewAlt;
  privacyLink.href = `${repositoryUrl}/blob/main/PRIVACY.md${isRussian ? "" : "#english-version"}`;
}

async function loadLatestRelease() {
  try {
    const response = await fetch("https://api.github.com/repos/0xccbox/fetu/releases/latest");
    if (!response.ok) return;
    const release = await response.json();
    if (!Array.isArray(release.assets) || !release.tag_name || !release.html_url) return;
    latestTag = release.tag_name;
    releaseLink.href = release.html_url;
    for (const link of document.querySelectorAll("[data-asset]")) {
      const pattern = downloadPatterns[link.dataset.asset];
      const asset = release.assets.find(({ name }) => pattern.test(name));
      if (asset?.browser_download_url) link.href = asset.browser_download_url;
    }
    renderLanguage();
  } catch {
    // Static links lead to the latest release when GitHub’s API is unavailable.
  }
}

languageButton.addEventListener("click", () => {
  activeLanguage = activeLanguage === "ru" ? "en" : "ru";
  renderLanguage();
});
renderLanguage();
languageButton.hidden = false;
loadLatestRelease();
