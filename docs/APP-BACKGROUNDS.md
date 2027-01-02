# App-native background transparency

Open Settings → Appearance → App transparency and enter a name or window class. Valora distinguishes automatic adapters, native guides, and unsupported applications.

| Application | Capability |
| --- | --- |
| Kitty | Native `background_opacity` |
| foot | Native `alpha` for the light and dark color palettes |
| Ghostty | Native `background-opacity` |
| Alacritty | Native TOML `window.opacity` |
| [Rio](https://rioterm.com/docs/config) | Native TOML `window.opacity`; current ordinary Linux configuration |
| [WezTerm](https://wezterm.org/config/lua/config/window_background_opacity.html) | Native Lua `window_background_opacity`; automatic changes only for the simple declarative formats described below |
| [Zen Browser](https://docs.zen-browser.app/guides/about-config-flags) | Manual guide to the Linux UI transparency switch; no browser profile editing |
| [Konsole](https://docs.kde.org/stable_kf6/en/konsole/konsole/profiles.html) | Manual guide to the active profile's appearance/color scheme |
| Other applications | No native adapter; no whole-window fallback |

Automatic changes are per application configuration, not per title, running window, or desktop workspace. The slider covers 0–100%. **Hide background** requests zero background alpha. Select the same button again for a solid background. Remove the rule to restore your original configuration. Rendering remains the application's responsibility: terminal images, glyphs and explicitly painted backgrounds follow their own renderer and theme. Valora does not add opacity rules to Hyprland or restart the compositor. Reopen the application if its config is not reloaded automatically.

For Rio, Valora accepts ordinary TOML and preserves every other parsed setting. It refuses custom `RIO_CONFIG_HOME` and legacy top-level opacity keys. WezTerm supports an empty/absent default config or `return {}`, a simple multiline `return { ... }` table containing scalar literal fields, or the documented `local config = {}` / `wezterm.config_builder()` pattern followed by literal scalar assignments and `return config`. It never executes Lua or imports a module. Nested tables, computed values, multiline strings/comments, arbitrary code, multiple candidate files, or a `WEZTERM_CONFIG_FILE` environment override require manual editing. Application-specific startup overrides may also bypass the standard config location.

Each explicit edit writes a single marked block atomically. Removal restores the former bytes, unless a conflicting edit or unsupported configuration makes it unsafe to proceed. Linked files/directories and unusual ownership are rejected. Only the displayed app is edited; importing a shell profile does not apply its background rules.

Zen's `zen.widget.linux.transparency` is a boolean switch for the browser UI; it is not a universal web-page transparency control. Do not enable `browser.tabs.allow_transparent_browser` if websites should retain their backgrounds. Change or revert the preference inside Zen. Konsole offers color scheme background transparency inside its profile editor; use Konsole's own interface to save or revert it.

Automated tests cover round-trip configuration fixtures, path/conflict refusal, app capability matching, and Settings input/guide behavior using offscreen Qt. The tests do not verify renderer output in an installed Rio, WezTerm, Zen, Konsole or physical Hyprland session.
