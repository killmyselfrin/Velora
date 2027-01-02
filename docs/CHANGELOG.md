# Valora changelog

## Unreleased · Éther

- Keep application background edits on the selected app. If its native configuration rejects a new rule, return keyboard focus to search and leave previously saved rules untouched.
- Fit app and schedule rules on small screens with one automation switch. Open the start time directly from Settings search.
- Translate palette roles and preview valid hex colors as you type. Saving a draft no longer requires pressing Enter on the color field first.
- Resume interrupted motion previews from the current frame and show the direction and amount of stereo balance beside the compact EQ.

- Bring the new studios into Valora Nocturne: native themed color picker, recognizable shell material and motion previews, grouped EQ with log-frequency guides, scene policy groups and 24-hour schedule strips. No new rendering backend or settings migration.

- Improve attached launcher and bar surface geometry, preserve shoulder outlines, and use local seam-aware material refraction; independent compositor layers remain.
- Introduce Motion Studio with live shared spring and inertia tuning plus independent Hyprland easing.
- Extend Scenes with daily/weekday schedules, explicit manual override, temporary still wallpapers and palette, theme/widget visibility and quiet interface feedback.
- Add portable fixed appearance designs to Theme Studio with staged material, color, typography and shape editing.
- Preview opt-in native PipeWire stereo EQ/balance, an optional SC4 compressor and one explicit saved custom profile; no automatic routing.
- Use optional Valora Core CPU/RAM lease-backed dashboard samples with local fallback, and add normalized read-only Hyprland/Sway/Niri diagnostics. Hyprland remains the sole product target.

- Follow edits with a short caret trail in search, Settings, unlock and authentication fields. The trail reads cursor geometry only and respects reduced motion and gaming mode.
- Group network controls above sliders, keep the current track within reach, and anchor session actions below scene presets. The compact player shares its live controls with the expanded view.
- Set supported app backgrounds to 100% transparency with **Hide background**. Removing a rule restores the original native configuration. No compositor restart or whole-window opacity change is required.
- Make room for translated Settings headings at widths below 300 logical pixels.

- Keep one Context Island as it changes between actual media transport, timer, notification count and attached search; recording and privacy always take precedence.
- Edit independent per-display lock compositions and move the clock and side cards safely. Privacy remains global and the unlock area stays fixed.
- Audition a local wallpaper and Material You palette in the interactive shell preview; use bounded transitions and a poster fallback for live wallpaper.
- Open compact Control Center sections from the originating bar, including vertical bars; expand to the full dashboard and use the restrained sand finish.
- Match the first-run Welcome and responsive SDDM visual identity. Add distinct weather, search, screen-time, integration, capture, backup, language and motion previews.
- Add background-only adapters for Rio and simple WezTerm configurations plus native transparency guidance for Zen and Konsole. Unsupported apps remain unchanged.
- Reuse the Vela flight frame driver, pause covered ambient motion, and extend performance diagnostics with interval CPU p95 and memory/thread/FD changes.

- Edit the real desktop in a reduced, aspect-preserving canvas beside a scrollable widget catalog. Preview actual widget faces, select or add them, and edit placement without scaling the controls. Narrow screens use a compact bottom catalog.
- Follow the same quantized seam throughout the Context Island/Launcher transition. Partial reversals use the remaining travel; glass follows individual corner contours and fades refraction at joined edges. Sand and Satin have distinct stationary texture, with a rounded matte fallback.
- Preview lock layout, privacy and dimming against each display's real wallpaper and aspect ratio, then apply or cancel as a single edit without starting authentication. The shared style is the fallback for display overrides.
- Refine the Nocturne briar network with layered roses and adaptive spacing; focus highlights the corresponding branch. Vela makes a short contextual return gesture and rests when idle.
- Polish all 24 Settings headers and the shared navigation, tab and form components. Long localized tabs scroll instead of clipping; keyboard deep links reveal even oversized cards.

- Switch launcher modes with **Ctrl + 1** through **Ctrl + 5**. Keep the query and follow the selection in Context Island, settings, search and workspace indicators. Interrupt opening or closing panels without waiting for the animation.
- Open the expanded Control Center on smaller displays. Navigate power actions with the keyboard, open the clipboard and seek through a track on release. Missing audio devices have a separate state from mute.
- Use the same icon to identify a control on its settings page, in search and on Home. Keyboard focus follows the selected control as a page resizes.
- Open a search result for recording, a bar style or a quick tile and use the keyboard straight away. Jumping to an unavailable action clears focus from the previous setting.
- Use the calendar on compact displays, including a vertical bar. The clock, lock dashboard and Weather page share one forecast. The lock falls back to the current week and hides missing sensors.
- Zoom the lock preview without starting authentication. Password dots appear only on the active display. A covered video wallpaper resumes at the same position while other displays keep playing.
- Limit the artwork color cache, stop scheduling extractions in the background and report QML assignment errors without echoing private log messages.

**Изменения в разработке**

- Новые студии оформлены в едином стиле Valora Nocturne: нативный выбор цветов, миниатюры привычных поверхностей, общий блок эквалайзера с частотной сеткой, сгруппированные режимы и шкала расписания на 24 часа.

- Уточнена геометрия соединения поиска с островком, сохранены обводки внешних плеч; отдельные слои композитора остаются.
- Студия анимаций с жёсткостью, инерцией и кривыми Hyprland; студия режимов с расписанием, временной темой, обоями, палитрой и тихой обратной связью.
- Студия тем сохраняет переносимый дизайн с цветами, формой, шрифтом и материалом после предпросмотра.
- Экспериментальный Valora Audio: стереоэквалайзер, баланс, опциональный компрессор и сохранение собственного профиля; автоматической маршрутизации нет.
- Опциональный Valora Core обслуживает метрики CPU/RAM сводки; добавлена диагностика Hyprland, Sway, Niri только для чтения. Рабочий продукт по-прежнему предназначен для Hyprland.

- Единый Dynamic Island плавно меняется между плеером, таймером, числом уведомлений и поиском. Приоритет записи и приватности сохранён.
- Позиции часов и боковых карточек блокировки сохраняются для каждого дисплея. Приватность общая; ввод пароля остаётся на месте.
- Предпросмотр обоев и палитры Material You показывает несколько поверхностей оболочки без сохранения до применения. Плавная смена палитры и постер для видео.
- Центр управления открывается из соответствующего модуля панели на нужном дисплее. Компактные вкладки, полная панель и песочная текстура.
- Единое оформление приветствия и SDDM, адаптивная раскладка; специализированные разделы погоды, поиска, экранного времени, интеграций, захвата, резервного копирования, языка и анимаций.
- Добавлена нативная прозрачность фона Rio и простых конфигураций WezTerm, инструкции для Zen и Konsole. Неподдерживаемые приложения не изменяются.
- Vela использует общий кадр полёта и не анимируется под закрывающими поверхностями. Диагностика нагрузки показывает p95 интервальных значений CPU и изменения памяти, потоков и дескрипторов.

- Рабочий стол уменьшается с сохранением пропорций, рядом открывается прокручиваемый каталог с живыми предпросмотрами виджетов. На узких экранах каталог располагается снизу; элементы управления не масштабируются.
- Поиск следует за краем центрального островка на каждом кадре; при развороте анимации учитывается оставшийся путь. Стекло повторяет отдельные скругления, соединённые края не преломляют фон как отдельные поверхности. Sand и Satin различаются текстурой, упрощённый режим использует матовую форму.
- Редактор блокировки показывает обои и пропорции выбранного монитора. Компоновку, приватность и затемнение можно проверить, применить или отменить без запуска аутентификации. Общий стиль используется, если нет индивидуальной настройки экрана.
- Улучшены многослойные розы, ветви и размещение цветов на карте Nocturne; активное устройство подсвечивает ветвь. Vela коротко реагирует на завершение события и возвращается в покой.
- Доработаны заголовки всех 24 разделов, навигация, общие вкладки и поля настроек. Длинные локализованные вкладки прокручиваются, переход из поиска сохраняет доступность нужного поля.

- **Ctrl + 1** … **Ctrl + 5** меняют режим поиска с сохранением запроса. Активный режим виден в Context Island. Панели можно закрыть или открыть повторно во время перехода.
- Развёрнутый Центр управления помещается на небольшом экране. Доступны буфер обмена, выбор действий питания с клавиатуры и перемотка при отпускании ползунка. Отсутствие аудиоустройства отображается отдельно от выключенного звука.
- У параметра один значок в настройках, поиске и закреплённых строках. При изменении размера окна выделенное поле остаётся в зоне видимости.
- Из поиска можно сразу перейти с клавиатуры к записи экрана, выбранному стилю панели или плитке быстрых настроек. Если действие недоступно, Enter и пробел больше не меняют предыдущий параметр.
- Календарь учитывает размер экрана и положение бара. Раздел погоды, календарь и блокировка показывают общий прогноз. Без прогноза на экране блокировки видна неделя, без датчика температуры скрывается пустая карточка.
- В настройках можно увеличить предпросмотр блокировки. При вводе пароля точки видны только на активном мониторе. Видеообои под непрозрачными настройками встают на паузу и продолжаются с прежней позиции. На остальных мониторах воспроизведение продолжается.
- Обработка обложек запускается только при открытом плеере. Диагностика распознаёт ошибки присваивания QML и скрывает содержимое строк журнала.

## 2.0.0-rc.1 — Éther

**Release candidate.** Physical Hyprland, GPU, PAM and long-session validation are still required. See the [release checks](RELEASE-VALIDATION.md).

- Navigate settings with search, keyboard focus and pinned controls. Edit the bar, dock, widgets, materials, audio and displays in context.
- Use one launcher results list, one device picker per radio and a single file-selection flow tied to the active output.
- Keep local lyrics offline by default. Online lookups require explicit opt-in. The SDDM cache no longer publishes a source filename.
- Select only the Qt and GTK integrations you use. Shipped shaders work without an editor. Core capture tools are part of the minimal Arch profile.
- Check each selected bar window before accepting a new runtime. Live validation reports omit session IDs, window titles, monitor serials and playback metadata.
- Stage updates before activation, keep the installed profile and roll back the runtime and CLI together with `valora rollback`.

**Кандидат в релиз.** Для стабильного выпуска нужны длительный сеанс на реальном Hyprland, проверка видеокарты, устройств и аутентификации.

- В настройках появились закреплённые команды, поиск с учётом раскладки и переход по полям с клавиатуры. Панель, док, материалы, звук и дисплеи настраиваются на месте.
- Поиск приложений, выбор устройств и работа с файлами используют общие компоненты. Выбор обоев привязан к нужному монитору.
- Локальные тексты песен работают без сети. Обращения к LRCLIB требуют разрешения. Кэш SDDM больше не раскрывает имя исходного файла.
- Темы приложений и дополнительные эффекты устанавливаются по выбору. Редактор шейдеров не нужен для запуска. Базовый захват включён в минимальный профиль Arch.
- При запуске проверяется панель на каждом выбранном экране. Отчёт проверки исключает идентификаторы сеанса, названия окон и треков, серийные номера мониторов.
- Обновление сохраняет профиль и проверяет новую копию перед запуском. Команда `valora rollback` возвращает оболочку и CLI предыдущей версии.

## 2.0.0-dev — Éther

- Use Super + Shift + S for screenshots and Super + Shift + R to start or stop recording. Select a region or one display, opt into system audio and finish MP4 files from the bar or Control Center.

- Add four panel designs, a private lock layout switch, fullscreen timed lyrics and optional CAVA output.
- Keep per-monitor wallpapers across locking, simplify first run and group routine settings.
- Integrate the focus timer with notifications, filter common secret previews and remove credentials from Wi-Fi command arguments.
- Bundle attributed wallpapers, add an experimental update channel and include a draft Arch package.

## 1.3.0-dev — Media experience

- Start the 1.3 feature cycle from stable 1.2.1 with a dedicated media/player redesign instead of extending the old stacked-card composition.
- Move the media overlay out of the screen-center focus area and rebuild it as an adaptive edge player that shares one native MPRIS implementation across desktop and Gaming use.
- Keep Gaming Scene intentionally compact at 430×108 with artwork, title/artist, progress and previous/play-next while suppressing secondary album, volume, Raise Player and player-selection chrome.
- Add independent persisted `Player position` and `Gaming position` controls under Settings → Media & OSD with Top Left, Top Right, Bottom Left and Bottom Right choices.
- Replace the initial generic position rows with a visual Media Position Studio: separate Desktop/Gaming monitor previews, directly clickable corners, active-policy state and a live action that opens the real overlay from Settings.
- Apply corner changes live through `ValoraConfig` without shell commands or polling, with sanitized fallback to Bottom Right for invalid or legacy configuration values.
- Keep Lyrics attached to the selected media corner and let the Gaming position remain authoritative while Gaming Scene is active; lyrics-only stays a clean high-contrast overlay rather than inheriting the compact player geometry.
- Remove lyric-line scale animation and animated color/style/opacity Behaviors so synced text remains a stable reading target; only the ListView position may move to recenter the current line.
- Add compact elapsed/remaining timeline feedback around the existing seek slider without increasing the 430×108 Gaming geometry.
- Make Context Island a compact media entry point instead of a second partial player: clicking media context opens the dedicated overlay, and the Island stops duplicating track state while that overlay is visible.
- Coalesce Scene activation feedback so DND, Keep Awake and Game Mode changes applied by the Scene do not cascade into several distracting Context Island events; manual changes outside the transition window still surface normally.
- Preserve recording/privacy/transient-event priority above media/scene context and expose media-overlay/scene-transition state through runtime diagnostics.
- Preserve click-to-seek, LRCLIB resolution, player cycling, optional MPRIS volume and native `ValoraMedia` ownership without adding `playerctl` or presentation-layer shell processes.
- Expand the Media Overlay boundary across overlay geometry, native config persistence, Settings ownership, visual positioning, live preview, timeline feedback and Context Island handoff so the 1.3 interaction model cannot silently regress.
- Harden media/general/release CI dependency setup against unrelated hosted-runner Chrome apt Hash Sum mismatches while keeping runtime code unchanged.

## 1.2.1 — Lyrics flow hotfix

- Fix lyrics-only rendering for plain LRCLIB lyrics so non-synced text stays readable instead of inheriting the distant-line fade intended for synced lyrics.
- Keep lyric delegates at a stable width and animate the inner text instead, preventing active synced lines from being clipped at the left or right edge.
- Use high-contrast light lyric text with a dark outline over arbitrary application content while retaining artwork-derived accent on the active synced line.
- Add top and bottom breathing room so the first and last timed lines can move into the same centered reading position as the rest of the song.
- Rework synced lyrics into a clearer karaoke stack with animated active-line scale, neighboring-line fade and smooth recentering while preserving click-to-seek behavior.

## 1.2.0 — Contextual shell

- Add the native `ValoraScenes` subsystem with Balanced, Gaming, Focus and Work scenes persisted as runtime state outside the user's base configuration.
- Keep selected and effective scenes separate so automatic context switching can return to the user's chosen mode without overwriting persistent settings.
- Apply reversible runtime policies with baseline restoration for DND, Keep Awake and Game Mode instead of mutating `ValoraConfig`.
- Add event-driven application scene switching from the active Wayland `appId`, with conservative Steam/gamescope defaults, manual-override behavior and up to 64 custom rules.
- Support explicit exact, prefix and contains application rules; user rules take precedence over built-ins and exact Balanced rules can be used as exclusions from broader matches.
- Add a Scene rail to runtime Quick Controls / Control Center with direct mode selection plus AUTO/MANUAL switching state.
- Add Settings → Scenes with active/selected state, automatic switching, current `appId`, protected built-in rules and an explicit exact/prefix/contains rule editor.
- Add a per-Scene Behavior Editor for Gaming, Focus and Work with persisted runtime-only DND, Keep Awake, Game Mode, Dock and motion-cadence overrides while keeping Balanced as the baseline restore mode.
- Add Launcher 2.0 scene commands and contextual `/ assign`, `/ auto`, `/ rule` and `/ scene` management without embedding shell commands in the Launcher backend.
- Replace Gaming Scene idle Quick Access with six live native actions: Microphone, Audio Output, Record Gameplay, Game Mode, DND and Media.
- Add native PipeWire output cycling through `ValoraAudio` so Launcher can switch devices without directly invoking `wpctl`.
- Add the native `ValoraRecorder` service over the validated recording script with fullscreen/region capture, audio, clean stop, external-session detection, elapsed time and IPC status.
- Evolve Context Island 2.0 with persistent gameplay recording, elapsed time, direct Stop control, scene-aware activity, and manual/automatic rule-reason feedback while preserving recording/privacy/media priority.
- Apply Scene `dockPolicy` as a temporary runtime overlay so Gaming/Focus can hide Dock and release its exclusive zone without rewriting dock preferences; hover/forced-open reveal remains available.
- Apply Scene `motionHint` as a temporary cadence overlay over the user's Style Studio motion scale: Gaming fast motion uses 0.72× duration, Focus quiet motion 0.82×, and Balanced/Work remain at 1.0×.
- Keep Game Mode responsible for expensive transform suppression and preserve the user's reduced-motion threshold independently of Scene cadence.
- Expose active scene, matched rule, effective policy and recorder state through runtime diagnostics.
- Require Scenes, Recorder and Settings Scenes in the validated runtime payload and expand the dedicated Scenes boundary workflow across persistence, rules, native actions, Context Island, Dock and Motion integration.
- Update fullscreen validation so Scene-aware Dock hiding preserves the independent fullscreen reveal, input and exclusive-zone boundary.
- Keep the stable updater on the official `main` channel; once 1.2 lands in `main`, existing stable installations detect it through the normal Check / Update now flow.

## 1.1.0 — Whole-shell polish

- Start the post-1.0 polish cycle while keeping the stable registry/router/config architecture intact.
- Increase Settings workspace breathing room and rebalance the global search/command chrome.
- Improve Settings navigation, page headers and profile affordances with more readable typography and spacing.
- Increase control-row hit areas and text hierarchy for toggles, numeric controls, choices and text inputs.
- Add explicit section scroll feedback and wider content geometry for long Settings pages.
- Rebalance Theme Library, user preset management, Style Studio, accent controls and Advanced Surfaces around the 1.1 Settings scale without changing theme/config semantics.
- Rework Widget Studio and its primary/secondary rail editor with a larger live preview, clearer composition controls and consistent scroll feedback.
- Bring Sakura ambience controls in Appearance onto the same typography, spacing and choice-button scale as the rest of Settings.
- Rebalance Bar & Dock Studio, horizontal/vertical layout editing and Settings-only bar/dock previews without changing runtime Bar or Dock geometry.
- Rebalance Quick Controls Studio preview, active/available tile lists, reorder actions and slider previews while preserving the quick-control layout model.
- Rework Displays presentation with a larger monitor canvas, clearer cards and safer Apply/Keep/Revert hierarchy while preserving monitor IPC and the timed rollback path.
- Rebalance Graphics & Drivers around larger hardware/status/update cards without changing Polkit, package filtering or driver-family safety.
- Bring Keyboard & Motion, Backup & Restore, Language and About onto the same 1.1 visual scale while preserving keybind, restore, locale and updater behavior.
- Complete a Control Center polish pass across the panel shell, runtime Quick Controls, device picker, notifications and notification cards without reintroducing duplicate audio or microphone controls.
- Rebalance Launcher search, mode chips, pinned applications, quick actions and result rows while preserving ranking, mode prefixes and execution semantics.
- Scale Wallpaper Selector navigation, gallery metadata and footer controls without changing preview, apply, random, directory or video behavior.
- Rework Overview / Spaces presentation across workspace cards and window rows while preserving O(1) workspace lookup, Hyprland dispatch and direct Wayland activation.
- Rebalance Media Overlay, lyrics presentation and transport controls while keeping MPRIS, seek, synced lyrics and lyrics-only rendering intact.
- Refine the native OSD without changing Context Island suppression or brightness/gamma/audio event routing.
- Rework Session Screen presentation while retaining the 10-second destructive-action confirmation and package/download warnings.
- Validate Lock Surface, Context Island, OSK, Task Manager, runtime Bar and Dock as already compatible with the 1.1 scale instead of creating cosmetic rewrites around security or density-sensitive behavior.
- Rebalance DropShelf panel/item geometry while preserving URI drag-and-drop, MIME payloads and open/reveal/copy/remove behavior.
- Rebalance the Polkit authentication dialog without changing the PolkitAgent request lifecycle, password masking, submit or cancel semantics.
- Rework the left navigation sidebar and desktop context menu around larger everyday controls while keeping the sidebar free of duplicate microphone/device selection UI.
- Rebalance Screen Translator panels and actions while preserving the capture → OCR → translation → JSON → clipboard pipeline.
- Reduce runtime overhead by keeping Left Sidebar audio refreshes inside the existing PipeWire cache and by replacing unnecessary login-shell probes in Game Mode and System Info with non-login shell execution.

## 1.0.0 — First stable release

- Add native configurable desktop widgets for clock/date, live context, system status and ambient copy, with a dedicated searchable Settings page and compact layout.
- Rework Control Center quick tiles into a roomier two-column composition with softer entrance and ambient motion.
- Make the Welcome reveal follow the shared motion scale and derive its tour count from the onboarding model.
- Remove the obsolete custom-widget SDK and example that referenced retired runtime namespaces.
- Correct active project links to `killmyselfrin/Velora`.
- Remove obsolete Settings V1/V2 implementations and point architecture/CI validation at the sole active Settings V3 surface.
- Advance config and audit contracts to schema v11 for the native desktop-widget settings.
- Keep Desktop Widgets visible near the top of Settings navigation and expose a clear scroll indicator on shorter displays.
- Replace the wallpaper grid with a large horizontal snap carousel supporting mouse-wheel, touchpad and keyboard browsing while preserving folders, previews and video entries.
- Replace the placeholder desktop composition with a dedicated native widget module containing responsive clock, media/context, system and ambient cards.
- Guarantee widget stacking by separating wallpaper (`Background`) and widget (`Bottom`) layer-shell levels.
- Turn the Desktop Widgets settings page into a visual Widget Studio with a live composition preview and large per-widget controls.
- Give every native Settings section a consistent visual hero with identity, description and control count instead of opening on an anonymous flat list.
- Add native balanced/left/right desktop-widget compositions plus live scale and opacity controls, using Valora-owned editor and composition APIs.
- Advance native configuration and integrity checks to schema v12 for persisted widget composition settings.
- Add a Valora-owned theme catalog loader and deterministic CLI importer/exporter.
- Keep bundled product themes in Valora-owned QML and user themes in `~/.config/valora/themes.json`.
- Load user themes live in the existing Theme Library with validation and atomic writes.
- Replace the stale legacy flake with native Valora packages plus NixOS and Home Manager modules.
- Complete the standalone runtime boundary and remove the final third-party palette catalog from the active theme system.
- Promote the committed product version from development builds to `1.0.0`.

## 0.10.0-dev — Standalone + Minimal Theme System

- Shift the active Valora visual direction from cyber-noir/neon toward Japanese minimalism while preserving the established UI layout and interaction model.
- Add a native whole-shell theme engine driven by shared `ValoraTheme` tokens and persisted through `ValoraConfig.themePreset`.
- Add the Settings `Theme Library` with live miniature shell previews and instant preset application.
- Ship eight initial presets: `Zen Mist`, `Paper`, `Sakura`, `Matcha`, `Slate`, `Sand`, `Sumi` and `Midnight`.
- Make `Zen Mist` the default: warm off-white frosted glass, charcoal text, thin borders, quiet accents and restrained motion.
- Keep `Sumi` and `Midnight` as coherent dark minimalist alternatives instead of maintaining a separate dark-only UI implementation.
- Restyle Settings, Settings Home, Control Center, Launcher, Context Island, Dock, Media Overlay, notifications and Overview/Spaces around the shared minimalist surface hierarchy.
- Remove decorative neon halos and the hard-coded cyber-noir Quick Control palette from primary shell surfaces.
- Extend Settings/global-search, core-framework and visual audits so theme selection, catalog registration, persistence and minimalist shared-surface contracts cannot silently regress.
- Complete the source/static standalone migration boundary: the active shell, services, configuration framework and visible runtime are Valora-owned, while remaining hardware/session validation stays explicit.
- Add an automated source-lineage/license audit that distinguishes removed upstream runtime dependencies from retained GPL/data/asset provenance.
- Add reproducible source release packaging from committed `HEAD`, version consistency checks and SHA-256 verification through the release-boundary CI workflow.
- Make the Valora product runtime explicitly Hyprland-only while keeping `ii-upstream` as a diagnostic fallback family.
- Add `ValoraState.qml` so product-only ephemeral state survives end4 foundation refreshes.
- Add `ValoraPrivacy.qml` over Quickshell PipeWire for live microphone, camera and screen-capture context.
- Wire Context Island to live MPRIS, active-window and privacy data.
- Activate a Valora-native horizontal bar while retaining mature workspace, tray and system providers.
- Add a dedicated Valora launcher over `LauncherSearch` with keyboard navigation and native IPC.
- Add a fullscreen-friendly Valora media overlay over the mature MPRIS backend.
- Replace the visible volume/brightness/gamma OSD with `ValoraOsd.qml` while retaining Audio, Brightness and Hyprsunset providers.
- Replace the visible notification popup with `ValoraNotificationPopup.qml` while retaining the mature notification server, persistence, timers and actions backend.
- Add a shared native notification card and notification center used by the Valora Control Center.
- Replace compatibility right-sidebar quick controls with `ValoraQuickControls.qml`, including Wi-Fi, Bluetooth, Night Light, Game Mode, idle inhibition, EasyEffects and native brightness/audio/microphone sliders.
- Remove the quick-control `jq` probe by parsing Hyprland JSON directly in QML.
- Replace the top-level Settings compatibility shell with `ValoraSettingsContent.qml`, a Hyprland-only Valora navigation layer over the mature configuration pages.
- Add `ValoraSettingsHome.qml` as the wallpaper-backed Control Deck home surface with live context/system state.
- Replace the visible wallpaper selector with `ValoraWallpaperSelector.qml` while retaining the mature `Wallpapers` service, preview and background transition path.
- Replace the visible desktop context menu with `ValoraDesktopMenu.qml` while retaining background click coordinates, DropShelf and wallpaper services.
- Expand the `valora` CLI with `media`, `desktop`, `wallpaper`, random-wallpaper control and batch diagnostics for dependencies, services and graphics.
- Add `./install-valora.sh --deps` and `--no-start`; dependency installation stays pinned and GPU-driver mutation remains explicit.
- Expand static CI/audit coverage for native-surface registration, desktop/control/settings ownership boundaries, IPC routing, Hyprland product boundaries and upstream-refresh safety.
- Treat static validation as a structural gate only; the batch still requires a real Hyprland + Quickshell runtime pass before merge/release.

## dev-0.1
- Created from Valora base.
- Retained full Valora settings/config architecture.
- Added Valora compatibility launcher.
- Rebranded Settings window titles.
- Replaced sidebar media widget with a Valora MPRIS/CAVA player.
- Added initial product direction for Living Theme, Game Media Overlay, Focus Scene, Context Island, app profiles, and Japanese visual presets.

## 0.4.2-dev
- Fix HyprlandData singleton registration in services/qmldir.
- Fix Hyprland workspace/window data access under Hyprland.
- Harden Background.qml against transient missing client data.
- Fix undefined boolean binding in Valora Island media pulse.

## 0.9.0-dev — Context Foundation

- Turn Context Island into a priority-based state surface for recording, microphone/privacy, media and active-window context.
- Add reusable Valora quick tiles and a seekable MPRIS media card.
- Rework Control Center with Wi-Fi, Bluetooth, Focus and Night Light tiles plus privacy state.
- Add keyboard selection and quick actions to the Valora Launcher.
- Add wallpaper-backed Settings Control Deck home surface.
- Implement a real floating game media overlay and `SUPER + SHIFT + M` Hyprland binding.
- Expand the Valora config namespace for Context Island, Control Center and gaming behavior.
- Keep old shell identity out of primary UI, launcher and installer while backend replacement continues incrementally.
- Extend `valora-audit.sh` to validate primary QML/import/identity boundaries.
