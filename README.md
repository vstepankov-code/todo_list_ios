# Колли — iOS

SwiftUI-приложение семейных дел. Тот же API, что у Android и `todolist_backend`: `https://colliestar.com/`.

Открывается в Xcode 16 как `Collie.xcodeproj`. Сборка только на Mac. Идентификатор `com.colliestar`, iOS 17.

Тексты берутся из `GET /api/v1/i18n/catalog` и кэшируются на устройстве. До первой загрузки на экране видны ключи каталога.

## Блоки

1. Устройство и гость — `Collie/Identity`, `Collie/Session`
2. Каталог строк — `Collie/I18n`
3. Семья, задачи, проверка, награды — `Collie/Domain`
4. Состояние оболочки — `Collie/Shell`
5. Экраны — `Collie/Screens`
