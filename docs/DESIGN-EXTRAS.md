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
The Papirus panel previews four installed package icons; choose Papirus in
your application's icon theme preferences if supported. Valora neither
rewrites the icon theme nor changes system icons or builds a cache. No
third-party theme/icon assets are bundled by this feature.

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
- Здесь же можно посмотреть четыре цвета папок Papirus, установленных
  локально. Сам выбор темы значков остаётся в настройках приложения.
  Valora не заменяет общесистемные значки и не меняет цвет чужих ресурсов.

## Validation boundary

The Qt offscreen tests exercise real Timeline keyframes, the optional module,
software fallback, intro input and teardown policy, plus native Settings
geometry and pointer actions. A temporary package fixture exercises per-process
Kvantum override and Papirus read-only discovery. Real Hyprland/GPU frame
pacing, physical display refresh and actual Kvantum-rendered external
applications must be verified separately; these tests do not establish them.
