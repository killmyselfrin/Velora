# Spaces: workspace and window navigation

Overview keeps the configured workspace count and column density. Each card
shows at most four window rows, or fewer in a short card. A busy workspace has
a range counter and previous/next arrows instead of an inactive `+N` count.
All windows can be opened or dragged without enlarging the workspace grid.

- Click a card's arrow to page through its windows. Clicking a disabled arrow
  or the page counter does not activate the workspace.
- Click a window to open it. Drag a window row to another workspace to move
  that exact window; the existing compositor address validation applies.
- Use the arrow keys to select a workspace, `1`–`9` / `0` to open a workspace
  position, or Enter on a selected workspace card to open it.
- Press **Page Up / Page Down** on the selected card to browse its windows.
  Focus returns to that card; Tab then enters the visible window rows. Press
  Enter on a focused window to activate it, or use the accessible button action.
- Escape closes Overview. Paging and activation are paused during a drag.
  If the window disappears during a drag, the drag proxy is canceled.

The selected workspace preview is still one frame, never a live stream. The
preview source stays tied to the active or first available window; changing
pages doesn't request another screenshot. Gaming Mode continues to disable
capture. The window model is still the compositor's native model; paging
creates only the current few delegates, with no new polling or timers.

## Русский

В обзоре рабочих пространств Valora сохраняются число карточек и выбранное
количество столбцов. В карточке отображается до четырёх окон; если окон больше,
вместо неактивного `+N` появляются стрелки и диапазон номеров окон. В маленькой
карточке количество строк уменьшается, а остальные окна остаются доступными.

- Нажмите стрелку в карточке, чтобы перейти к другим окнам. Нажатие на
  неактивную стрелку не переключает рабочее пространство.
- Клик по окну активирует его. Перетащите строку окна на другую карточку,
  чтобы переместить именно это окно.
- Стрелки выбирают рабочее пространство, `1`–`9` / `0` открывают его по
  позиции. Enter открывает выбранную карточку или окно с фокусом.
- **Page Up / Page Down** листают окна выбранной карточки; Tab переводит
  фокус на строки текущей страницы. Escape закрывает обзор.

Перелистывание не запускает повторный захват. Сохраняется одноразовый кадр
выбранного пространства; в игровом режиме захват отключён. Во время
перетаскивания перелистывание и активация не выполняются, а при исчезновении
окна перетаскивание отменяется.

## Validation

`tests/test-overview-pages.py` exercises the real coordinator, workspace cards,
window rows, key and pointer gestures, accessibility action and drag proxy
with synthetic Wayland objects and a simulated layer-shell host. It opens the
11th window by pointer and keyboard, moves it by exact address, tests model
removal mid-drag, preview loader identity, Game Mode and narrow cards. This
is not a physical Hyprland compositor/capture or GPU pacing test.
