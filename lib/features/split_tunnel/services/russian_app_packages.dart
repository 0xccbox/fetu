/// Пакеты российских приложений, которые можно полностью вывести из-под VPN.
///
/// Список собран из каталога российских сервисов (`SmartServiceCatalog`) и
/// дополнен фактическими package id ключевых приложений (Госуслуги, Max, банки,
/// маркетплейсы, экосистемы Яндекса и VK). Неизвестные/неустановленные пакеты
/// безопасно игнорируются при применении фильтра Android `VpnService`.
library;

/// Идентификаторы пакетов российских приложений (стабильные, только константы).
const List<String> russianAppPackages = <String>[
  // Госуслуги, госсервисы и финансы
  'ru.rostel.gosuslugi',
  'ru.gosuslugi.gosuslugi',
  'ru.gosuslugi.goskey',
  'ru.nspk.mirpay',
  'ru.sberbankmobile',
  'com.sberbank',
  'com.idamob.tinkoff.android',
  'ru.tbank',
  'ru.vtb24.mobilebanking.android',
  'ru.alfabank.mobile.android',
  'ru.gazprombank.android.mobilebank.app',
  'ru.raiffeisennews',
  'ru.sovcomcard.halva.v1',
  'ru.yoo.money',

  // Связь и операторы
  'ru.mts.mymts',
  'ru.beeline.services',
  'ru.megafon.mlk',
  'ru.tele2.mytele2',

  // Экосистема VK, Max и почта
  'ru.oneme.app',
  'com.vkontakte.android',
  'com.vk.vkvideo',
  'ru.ok.android',
  'ru.vk.store',
  'ru.mail.mailapp',
  'ru.mail.cloud',
  'ru.rutube.app',

  // Экосистема Яндекса
  'ru.yandex.searchplugin',
  'ru.yandex.mail',
  'ru.yandex.yandexmaps',
  'ru.yandex.yandexnavi',
  'ru.yandex.music',
  'ru.yandex.disk',
  'ru.yandex.taxi',
  'ru.yandex.translate',
  'ru.yandex.telemost',
  'ru.yandex.cloud',
  'ru.yandex.androidkeyboard',
  'ru.yandex.key',
  'ru.yandex.dzen',
  'ru.kinopoisk',

  // Маркетплейсы, магазины и доставка
  'com.wildberries.ru',
  'ru.ozon.app.android',
  'com.avito.android',
  'ru.beru.android',
  'ru.dns.shop',
  'com.lamoda.lite',
  'ru.sbcs.store',
  'com.alibaba.aliexpresshd',
  'ru.aliexpress.buyer',

  // Транспорт, доставка и сервисы
  'ru.rzd.pass',
  'ru.aviasales',
  'com.cdek.app',
  'com.octopod.russianpost.client.android',
  'ru.dublgis.dgismobile',
  'ru.hh.android',
  'ru.ivi.client',
];
