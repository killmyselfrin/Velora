# Scene Studio / Студия режимов

Open **Settings → Scenes → Schedule** (Настройки → Режимы → Расписание).
Add a local wall-time interval in 24-hour `HH:mm` format, choose every day,
weekdays or weekends, and select Balance, Gaming, Focus or Work. End times
are exclusive; a range crossing midnight belongs to the day it started on.
For example, Friday 22:00–Saturday 06:00 is a weekday range if weekdays
is selected. An equal start/end is invalid. The maximum is 24 distinct
intervals. Editing an existing rule avoids duplicating it.

Priority: manual selection until the active app changes or you explicitly
resume automatic switching; then the first matching existing app rule
(including the builtin gaming rules); then the newest matching schedule;
then the regular selection. The master automatic switch disables both
app rules and schedules. The native Quickshell minute clock is enabled only
while automatic switching is enabled and at least one schedule exists.
No window polling or commands are added.

Under **Scene behavior**, each of Gaming, Focus and Work can override the
base theme (the existing Material You/manual role overrides remain effective)
and temporarily hide desktop widgets. Missing/deleted theme IDs fall back
to your regular theme; the widget editor remains visible when explicitly
opened. Leaving the scene restores your regular theme/widget behavior
without writing global config or changing widget layout. Existing dock,
notification, idle inhibition, performance and motion policies still apply.
The regular selected scene remains persisted, while active automation
is evaluated on startup rather than saved as a manual choice.

State file schema 4 extends schema 3 with schedules and two optional policy
fields. Older records inherit the theme and widget settings and have no
schedules. Existing custom app rules are retained.

Local offscreen tests exercise the real scene policy methods with a
deterministic clock and active application, the actual Settings page through
its schedule controls, and the actual theme engine with a fixture runtime
policy. Physical compositor rendering, suspend/resume and clock changes
need validation on an installed Hyprland session. Per-scene wallpaper files,
audio DSP and night-light switching are not implemented by this slice:
uncoordinated changes to those persistent settings would not be reversible
on scene exit.

---

В расписании задайте время начала и окончания, дни и целевой режим.
Интервал через полночь относится к дню его начала. Сначала действуют ручной
выбор и правила приложений, затем последнее подходящее расписание. Вкладка
«Поведение режима» позволяет временно изменить базовую тему и скрывать
виджеты без перезаписи их настроек. При выходе из режима обычное оформление
возвращается. Правила приложений, сохранённые в предыдущей версии,
переносятся автоматически. Настройка расписания не меняет обои, звук и
ночное освещение. Проверка на физическом Hyprland пока не выполнена.
