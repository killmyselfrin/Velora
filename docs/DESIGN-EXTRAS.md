# Optional expressive design — Valora

The existing Nocturne materials, Motions and Material You color system remain
in charge. These extras are not required for startup or everyday rendering.

## Welcome animation

On Arch/CachyOS, `valora deps --effects` installs Qt Quick Timeline alongside
the existing optional renderers. Qt Quick Particles comes with the required
`qt6-declarative` package. Open Settings → About → Introduction → Show again.
The Vela ring uses the existing 950ms reveal progress as its keyframe clock,
with a single 20-particle accent burst that lasts at most 700ms. The optional
loader is destroyed when the reveal ends, is dismissed, or motion is disabled.
The basic butterfly animation works when the optional modules are unavailable;
software rendering, reduced motion and gaming policy omit the new effect.
No repeating particle scene, new background task or screen capture is used.

## Qt widget style and icon look

`valora deps --appearance` installs the existing qt6ct and GTK 3 integrations,
plus Kvantum and Papirus. In Appearance → Qt and GTK apps, **Check again**
refreshes capabilities after package installation. **Preview style** opens the
native Kvantum preview. Select the theme separately in Kvantum Manager if you
wish; Valora never modifies Kvantum's configuration. To apply the already
selected style to just one compatible Qt application, run:

```bash
valora themed --kvantum PROGRAM
```

This mode sets `QT_STYLE_OVERRIDE=kvantum` only for the launched process and
its children, not for the session. It does not change Qt6ct or GTK settings.
Launch the application normally to stop applying this override. Programs that
ignore widget styles and sandboxed programs may not see the host plugin.
The Papirus panel previews four installed package icons. The **Folder icon
theme** card can now export a separate theme for Violet, Blue or Grey. Use
**Export icon theme**, then select `Valora-Papirus-Violet`, `Valora-Papirus-Blue`
or `Valora-Papirus-Grey` in a compatible application's icon theme preferences
(for example, the icon theme selector in qt6ct). Launch/restart the application
if needed. Valora does not make the exported theme active for you.

The overlays follow the [freedesktop icon theme specification](https://specifications.freedesktop.org/icon-theme/latest/):
they inherit `Papirus` and use links to installed package icons for the seven
common folder names only. The optional sizes are detected from the source
package; 48 px is required, and existing monochrome 16 px variants are linked
unchanged when available. Other names inherit Papirus normally. No icon files
are copied, recolored or distributed; see the [Papirus project](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme)
for the original SVGs. Symbolic icons and application-specific folder names
remain unaffected unless the toolkit falls back to one of the exported names.

```bash
valora themed --papirus status
valora themed --papirus export violet
valora themed --papirus remove violet
```

Substitute `blue` or `grey` as desired. Exports are published exclusively into
`$XDG_DATA_HOME/icons/Valora-Papirus-*` (default `~/.local/share/icons`), never
replace a pre-existing directory, and require a regular user without sudo.
Symbolic links in the destination directory path are refused. Switch away from
the exported theme first, then use **Remove icon theme** or the CLI. Removal
checks the exact generated index, manifest and known links without following
output symlinks. Existing or edited themes are preserved; an intact overlay
can still be removed after uninstalling Papirus. Theme selection, system icons,
icon caches and application configurations are not changed.

## Русский

- `valora deps --effects` устанавливает необязательный Qt Quick Timeline.
  Qt Quick Particles уже входит в `qt6-declarative`. В разделе «О программе»
  повторите вступление: вокруг Vela появляется краткий контур и 20 частиц.
  После появления анимация выгружается, в игровом режиме и при сокращённой
  анимации эффект отсутствует. Основное вступление остаётся доступным.
- `valora deps --appearance` устанавливает необязательные Kvantum и Papirus
  вместе с существующими инструментами. В «Внешний вид → Приложения Qt и GTK»
  нажмите «Проверить снова», затем откройте предпросмотр SVG-стиля. Команда
  `valora themed --kvantum PROGRAM` применяет уже выбранный стиль Kvantum
  только к запущенной программе и её дочерним процессам. Обычный запуск
  программы ничего не переопределяет. Настройки Qt6ct, GTK и Kvantum сохраняются.
- Здесь же можно просмотреть цвета папок Papirus и экспортировать отдельную
  пользовательскую тему Violet, Blue или Grey. В настройках значков приложения
  выберите `Valora-Papirus-Violet`, `Valora-Papirus-Blue` либо `Valora-Papirus-Grey`.
  Valora не активирует тему самостоятельно и не меняет общесистемные значки.
  Стандартные значки наследуются от Papirus; семь распространённых значков
  папок получают ссылки на уже установленные цветовые варианты. Команды:
  `valora themed --papirus status`, `valora themed --papirus export violet`,
  `valora themed --papirus remove violet`. Перед удалением переключитесь на другую
  тему. Изменённые и чужие темы остаются нетронутыми.

## Validation boundary

The Qt offscreen tests exercise real Timeline keyframes, the optional module,
software fallback, intro input and teardown policy, plus native Settings
geometry and pointer actions. A temporary package fixture exercises per-process
Kvantum override, Papirus discovery, collision and symlink protection, plus actual Qt icon lookup and inheritance. Real Hyprland/GPU frame
pacing, physical display refresh and actual Kvantum-rendered external
applications must be verified separately; these tests do not establish them.
