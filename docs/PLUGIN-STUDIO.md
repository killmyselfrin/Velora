# Plugin Studio / Студия плагинов (optional)

Valora's own Nocturne surfaces, theme, overview and animation settings remain
available without any Hyprland plugins. **Settings → Plugin Studio** is an
experimental, local catalogue of optional compositor extensions. Use the
built-in search to open a card by name. No plugin code, binary, permissions,
startup hook, shader rules or global package dependencies are shipped.

| Project | Effect / Эффект |
| --- | --- |
| [HyprGlass](https://github.com/hyprnux/hyprglass) | Glass refraction, blur and edge highlights / Преломление стекла, размытие, блики |
| [Hyprliquid](https://github.com/zaregototsukai/hyprliquid) | Alternative Liquid Glass, Acrylic, Mica and Aero / Альтернативный рендерер |
| [HyprWindowShade](https://github.com/ManofJELLO/HyprWindowShade) | Per-window/layer shaders and animation / Шейдеры отдельных окон и слоёв |
| [Dynamic Cursors](https://github.com/VirtCode/hypr-dynamic-cursors) | Cursor physics / Физика курсора |
| [Hyprspace](https://github.com/KZDKM/Hyprspace) | Workspace overview / Обзор рабочих столов |
| [Hyprchroma](https://github.com/alexhulbert/Hyprchroma) | Guide only; old color-key experiment / Только инструкция; прозрачность по цвету |

## Use

1. Open the source link and review the project's code and instructions for
   your exact running Hyprland version. A plugin runs in the compositor's
   own process, not in an isolated Valora service. Incompatible or hostile
   code can crash the desktop or access your session.
2. Install your distribution's `hyprpm` if not already provided with Hyprland.
   Its [official documentation](https://wiki.hypr.land/hyprland-plugins/using-plugins/)
   describes the build dependencies and permissions. Valora does not install
   those dependencies automatically or request privileges itself.
3. **Update manager & plugins** opens a terminal, displays the fixed
   `hyprpm update` command, and waits for you to type `yes`. This is necessary
   on a fresh manager and can rebuild all installed plugin repositories,
   including ones not listed by Valora.
4. **Build in terminal** runs `hyprpm add <catalogue URL>` after the same
   explicit confirmation. This installs the repository; it does not
   enable the plugin in Valora. Refresh the catalogue afterwards.
5. **Enable in terminal** / **Disable in terminal** run the exact plugin ID
   after rechecking the manager state. hyprpm may ask for administrator
   authentication and can reconcile other enabled plugins.
6. **Reload enabled plugins** is a separate, global user action.
   **Remove repository** is offered only for a disabled, unloaded,
   verified single-plugin repository. For a repository with more than one
   plugin, such as HyprWindowShade, manage the whole repository manually
   after reviewing its contents.

If the terminal is not supported or a cache layout cannot be verified,
the catalogue remains available with upstream links and no mutation buttons.
The terminal accepts no free-form command or URL from the UI; the helper
uses a fixed allowlist, revalidates after confirmation, and does not use a
shell to run hyprpm. Do not use any of the manager's force options merely
to bypass ABI checks. If a compositor update breaks compatibility, use a
terminal or TTY to disable the offending plugin, rebuild with the
official manager or restart Hyprland as appropriate.

The catalogue separates stored hyprpm enablement from the actual loaded
plugin name. It does not claim that a name observed in the compositor
proves which binary was loaded. The current cache reader is deliberately
limited to the root-managed layout introduced in Hyprland v0.52 (schema
verified against upstream DataState.cpp in v0.52–0.57 and current main).
It never invokes `hyprpm list` as a background probe: upstream initializes
the state store with privileged commands if absent. It reads only local
repository records and checks the exact repository URL and manifest plugin
name before offering per-plugin operations. Unknown/malformed cache layouts,
name collisions and non-catalogue forks are not interpreted as the catalogue
plugin. There is no network polling or periodic process.

Choose **one** compositor glass renderer; the UI blocks enabling a catalogue
glass provider if the other appears installed in a conflicting state or
loaded. External configuration or manual plugin loading remains beyond
Valora's control. The optional background-sharing protocol of Hyprliquid is
not enabled or used. The existing Valora wallpaper-based effects remain
independent. Actual effects are configured via each project's upstream guide,
not silently applied to every application or to Valora's authentication
surfaces. Hyprchroma can hide any matching pixel including text/images, and
its old compatibility is unverified; Valora never builds/enables it.

## Использование

Откройте **Настройки → Студия плагинов**, изучите исходники через кнопку
«Исходники и настройки». Если менеджер ещё не настроен, нажмите
«Обновить менеджер и плагины». Команда откроется в терминале; введите
`yes` только если согласны. hyprpm сам может запросить пароль администратора.
Обновление и перезагрузка могут затронуть и другие установленные плагины.

«Собрать в терминале» добавляет репозиторий, а «Включить в терминале»
и «Отключить в терминале» отдельно управляют плагином. Обновите каталог после
завершения команды. Статус включения в hyprpm и факт загрузки по имени
показываются отдельно. При конфликте имён, неизвестном состоянии менеджера
или отсутствии Hyprland изменения не предлагаются.

Valora не меняет конфигурацию Hyprland, не активирует сторонние эффекты при
старте и не включает протокол передачи фоновых пикселей. Стеклянные
рендереры альтернативны друг другу; не включайте оба одновременно.
Hyprchroma доступен только как экспериментальная инструкция: прозрачность
по цвету может удалить элементы текста и изображений. Нативные настройки
прозрачности Valora не заменяются.

## Verification

The catalogue and argv/guard behavior are tested with fixture manager
records and a fake compositor/terminal. The QML page is tested offscreen.
Physical plugin builds, GPU rendering, compositor crashes/recovery and
actual Hyprland ABI compatibility remain live-test gates. No third-party
plugin is built or loaded in Valora CI.
