# Valora Audio · opt-in preview

Open **Settings → Sound & media → Valora Audio** (search “equalizer” or “эквалайзер”).
This is a native PipeWire filter-chain client, not a reskinned EasyEffects
window and not a microphone processor.

1. Select the physical stereo sink (speakers/headphones).
2. Choose Flat, Bass, Voice or Headphones, or adjust the five EQ bands
   (80 Hz to 8 kHz, -6 to +6 dB) and stereo balance. Settings are staged
   until Enable is pressed; there is no background config write.
   The frequency-response chart displays the real five biquads at a 48 kHz
   reference rate, before the independent preamp, balance and compression
   stages. It is not a live audio visualizer.
3. Enable **Stereo compressor** if the system has the optional SC4
   LADSPA stereo plugin from SWH, normally supplied by Arch's
   `swh-plugins` package. It uses linked stereo dynamics and no makeup gain.
   The plugin is not installed automatically; EQ and balance work without it.
4. **Save custom EQ** stores one custom headphone/EQ profile in the native
   Valora preferences; pressing **Replace saved EQ** explicitly replaces it.
   **Load saved EQ** stages only the five gains, balance and compressor choice.
   This action never selects an output or starts audio processing. If the
   saved compressor is now unavailable, switch it off before enabling.
5. Press **Enable audio engine**. Valora creates a virtual output named
   **Valora Audio** with a pinned playback path to the device.
   Valora does **not** make this output the default. Select it explicitly
   in your app or choose it through the ordinary Valora output selector.
   A session-manager auto-selection during startup aborts the new engine.
6. Press **Bypass audio engine** to remove only the dedicated client.
   Select your physical output first if you changed the default manually.
   To change bands while running, bypass first and then enable the new graph.
   There may be a short interruption for streams routed through Valora Audio.

No PipeWire config file, global routing command, default-sink write, compositor
restart or EasyEffects replacement is involved. The process is scoped to the
user's transient `valora-audio-engine.service`, tied to managed Valora and
graphical-session shutdown; it is not enabled at login. For a manually run
shell, use Bypass before exiting. Nothing is automatically restored after
logout/restart. The saved custom profile survives restarts; it stores no
physical target serial/name, enabled state, plugin path or command.
The EQ preamp conservatively attenuates the processing input by
the sum of positive band gains; balance attenuates one channel only.

The systemd user unit and both graph nodes must exist with both left and right
links to the chosen device before startup is considered successful. Virtual
and non-device-backed sinks are refused to avoid loops. The client does not
fall back to the default device on disconnect and the UI has a manual refresh.
If the hardware changes, bypass and recreate the graph. External WirePlumber
rules can affect link policy; the native output is not presented as ready when
the observed stereo links are incomplete.

Troubleshooting (installed path shown; there is no separate runtime service
install or package manager mutation):

```bash
python3 ~/.config/quickshell/valora/scripts/audio-engine.py status
python3 ~/.config/quickshell/valora/scripts/audio-engine.py stop
```

These commands check ownership before stopping the unit. Do not stop or
restart the PipeWire server. When tools, the session manager, or a supported
output are missing, the Settings card explains the unavailable state.

## Implementation and validation

- PipeWire's [filter-chain API](https://docs.pipewire.org/page_module_filter_chain.html)
  supplies stereo mixer and biquad processors, with an optional linked
  [SC4](https://github.com/swh/ladspa/blob/master/sc4_1882.xml) plugin.
- `pw-cli -m load-module` loads the filter into its own local instance and
  stays alive in monitor mode, as documented by [pw-cli](https://docs.pipewire.org/page_man_pw-cli_1.html)
  and its [1.4.2 implementation](https://github.com/PipeWire/pipewire/blob/1.4.2/src/tools/pw-cli.c).
  The helper uses native object serials and
  [target and disconnect properties](https://docs.pipewire.org/page_man_pipewire-props_7.html).
- `tests/test-audio-engine.py` covers the generated graph, numeric bounds,
  stereo link verification, optional compressor availability, device-backed
  targets, command arguments, ownership guard and auto-default rollback.
- `tests/test-settings-previews.py` loads the actual Settings device panel
  in Qt, selects a physical output and EQ preset with keyboard input,
  saves/loads the custom profile without starting the service, verifies
  the computed 0/+6/-6 dB reference responses, enables/bypasses through
  fixture services and checks compact layout. The persisted native
  `audio.customProfile` field defaults to null for old profiles; the config
  watcher test covers an old profile migration and strips target/enable
  fields from the saved custom preset (requires Quickshell).
- `tests/test-audio-dsp.py` is an optional C compiler/pkg-config + PipeWire
  development-header test. It loads the real SPA engine in-process with no
  server, passes the generated graph and processes synthetic 1 kHz tones.
  Tested against PipeWire 1.4.2: flat ratio 1.0/1.0, +6 dB with conservative
  trim and 0.5 balance 0.5/1.0, -6 dB 0.501187/0.501187. Real SWH SC4 processed
  a signal below threshold at 1.000011 and an asymmetric loud signal at
  0.337667/0.337667, confirming linked stereo dynamics. Run this manually
  with native development headers installed; it does not install dependencies.
- A private PipeWire 1.4.2 server invocation on the isolated development
  computer was blocked by the sandbox's socket restrictions. Consequently
  server stream creation, WirePlumber link behavior, real Bluetooth/USB/ALSA
  hardware, audible playback quality and latency remain unverified.
  Do not advertise this preview as a complete audio-engine replacement or
  certify the Stable release from the fixture results.
