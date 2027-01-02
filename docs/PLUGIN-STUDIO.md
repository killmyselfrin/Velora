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

### Dynamic Cursors configuration draft

Open **Settings draft** in the Dynamic Cursors card (or search for its name).
Choose Tilt, Rotate, Stretch or No motion, toggle shake-to-find and use a
bounded 4–8× magnification limit. Select the format of your own config
explicitly when both are eligible. Press **Copy config draft** to place the
exact snippet on the clipboard, then review and paste it manually. Changing
controls or opening the page never changes the clipboard, files, plugin
state or the compositor. The draft's values are examples, not current
settings readback. The legacy snippet requires the plugin to stay loaded;
the Lua snippet guards the plugin's presence.

The draft deliberately recognizes only exact clean Hyprland releases in
the [reviewed pin manifest](https://github.com/VirtCode/hypr-dynamic-cursors/blob/28228961a9919a18931b5707ab63f75652948cf0/hyprpm.toml):
0.52–0.54 and 0.55.0 document Hyprlang, 0.55.1–0.56.2 document both,
and 0.57.0–0.57.2 document Lua. In particular 0.55.0 explicitly does
not support Lua configuration in the pinned plugin. A recognized release,
catalogue URL, normal manager revision (no custom revision), enabled and
loaded name are necessary but not sufficient: the helper also probes the
three documented option types via bounded read-only `hyprctl getoption`.
Unknown or missing schemas, dirty/custom releases, missing plugin state or
unsupported format stay guide-only. The source link points to the reviewed
pin's README. Loaded names and option probes are not proof of the binary's
revision or physical ABI compatibility; hyprpm's cache hash may identify a
repository head rather than the built pin. There is no live apply path.

**Черновик настроек Dynamic Cursors:** наклон, поворот, растяжение или без
движения; поиск встряхиванием и ограничение увеличения 4–8×. Для
проверенной схемы можно выбрать формат своего файла и скопировать пример.
Это не текущие значения и не автоматическое применение. Valora не
изменяет файлы Hyprland и не перезагружает композитор. При неизвестной
версии или схеме остаётся ссылка на руководство.

### HyprGlass one-application example

The **Settings draft** button in the HyprGlass card opens a separate copy-only
Lua example. It is intentionally limited to the exact clean 0.57.0 and
0.57.2 Hyprland releases in the
[reviewed manifest](https://github.com/hyprnux/hyprglass/blob/b4a302e3714c73e8d0ac78df61775708cfe47a17/hyprpm.toml).
The corresponding plugin pins are v1.1.1 and v1.3.0; their READMEs and
`PluginConfig.hpp/.cpp` document the option names/types and the guarded
`hg.preset` and per-window tag API. The manifest has no 0.57.1 pin.
Earlier/unknown releases, custom revisions, absent live option types or a
competing glass renderer stay guide-only. As with the cursor draft, the
manager name/URL and actual option probes are evidence for the documented
schema, **not verification of the loaded binary or ABI compatibility**.

Choose one example, Kitty or foot, with its normal window class and its
own native transparent background enabled. The draft exposes conservative
glass opacity (0.2–1.0), blur radius scale (0–2), edge refraction (0–1) and
frosted grain (0–0.5). These are parameter values, not an optical rendering
preview. The copy button is inactive until a valid example app is explicitly
selected. The resulting snippet defines a uniquely named application preset
in the guarded Lua API and two dynamic per-window tags matching only the
anchored default class and `fullscreen = false`. It sets self-sampling
and x-ray to zero in that preset. No global preset or layer rule, no lock
or capture change, and no whole-window opacity rule is generated. The
plugin itself may manage compositor blur and shadows, as its README notes.

Review the exact upstream documentation and back up your config before you
manually paste a draft. If you have customized the app's window class, the
fixed example does not target it. Replace your own previous example block
rather than appending duplicates. Valora does not execute Lua, edit config,
load plugins, reload Hyprland or change the clipboard until you copy.

**Черновик HyprGlass:** для проверенной схемы Lua выберите Kitty или foot
со стандартным классом окна и нативной прозрачностью фона. Настройте
непрозрачность стекла, размытие, преломление и зернистость. Это значения
параметров без имитации шейдера. Скопируйте пример и применяйте его вручную.
Он задаёт отдельный пресет для выбранного неполноэкранного терминала,
не трогая общие настройки, слои, блокировку или захват. Самосэмплирование
и X-ray выключены в пресете; сам плагин может управлять тенями и размытием.
