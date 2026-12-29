{
  lib,
  stdenvNoCC,
  makeWrapper,
  bash,
  coreutils,
  findutils,
  gnugrep,
  gnused,
  gawk,
  procps,
  util-linux,
  systemd,
  quickshell,
  qt6,
  hyprland,
  networkmanager,
  networkmanagerapplet,
  wireplumber,
  pipewire,
  pulseaudio,
  bluez,
  blueman,
  upower,
  polkit,
  xdg-desktop-portal-hyprland,
  brightnessctl,
  ddcutil,
  grim,
  slurp,
  cliphist,
  ffmpeg,
  imagemagick,
  hyprsunset,
  wf-recorder,
  ydotool,
  easyeffects,
  fprintd,
  libqalculate,
  pciutils,
  tesseract,
  translate-shell,
  ripgrep,
  jq,
  libnotify,
  wl-clipboard,
  xdg-utils,
  xdg-user-dirs,
  matugen,
  cava,
  dbus,
  xdg-desktop-portal,
  xdg-desktop-portal-gtk,
  git,
  python3,
}:

let
  pname = "valora";
  version = lib.strings.trim (builtins.readFile ../VERSION);
  pythonEnv = python3.withPackages (packages: [ packages.pillow ]);
  qtDependencies = [ quickshell qt6.qt5compat qt6.qtmultimedia qt6.qtwayland qt6.qtsvg qt6.qtdeclarative ];
  qmlImportPath = lib.concatMapStringsSep ":" (package: "${package}/lib/qt-6/qml") qtDependencies;
  qtPluginPath = lib.concatMapStringsSep ":" (package: "${package}/lib/qt-6/plugins") qtDependencies;
  runtimeDependencies = [
    bash coreutils findutils gnugrep gnused gawk procps util-linux systemd
    quickshell hyprland networkmanager networkmanagerapplet wireplumber pipewire pulseaudio
    bluez blueman upower polkit xdg-desktop-portal-hyprland brightnessctl ddcutil
    grim slurp cliphist ffmpeg imagemagick hyprsunset wf-recorder ydotool
    easyeffects fprintd libqalculate pciutils tesseract translate-shell ripgrep
    jq libnotify wl-clipboard xdg-utils xdg-user-dirs git pythonEnv
    matugen cava dbus xdg-desktop-portal xdg-desktop-portal-gtk
  ];
in
stdenvNoCC.mkDerivation {
  inherit pname version;
  src = lib.cleanSource ../.;
  nativeBuildInputs = [ makeWrapper python3 ];
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    runtime="$out/share/valora"
    mkdir -p "$runtime/modules" "$runtime/panelFamilies" "$runtime/defaults" "$runtime/install" "$out/bin" "$out/libexec"
    cp shell.qml qmldir VERSION "$runtime/"
    cp -r modules/valora "$runtime/modules/"
    cp panelFamilies/ValoraFamily.qml "$runtime/panelFamilies/"
    cp -r defaults/native.json defaults/themes "$runtime/defaults/"
    cp -r install/arch "$runtime/install/"
    mkdir -p "$runtime/assets"
    cp -r assets/{icons,images,wallpapers,cursors} "$runtime/assets/"
    cp -r translations scripts "$runtime/"
    find "$runtime/scripts" -type f \( -name '*.sh' -o -name '*.py' -o -name valora \) -exec chmod +x {} +
    install -m 0755 scripts/valora "$out/libexec/valora-cli"
    chmod -R u+w "$runtime/modules" "$runtime/translations"
    bash scripts/prune-runtime.sh "$runtime"
    bash scripts/validate-runtime-payload.sh "$runtime"

    makeWrapper ${bash}/bin/bash "$out/bin/valora" \
      --add-flags "$out/libexec/valora-cli" \
      --set VALORA_RUNTIME "$runtime" \
      --prefix QML2_IMPORT_PATH : "${qmlImportPath}" \
      --prefix QT_PLUGIN_PATH : "${qtPluginPath}" \
      --prefix PATH : ${lib.makeBinPath runtimeDependencies}

    runHook postInstall
  '';

  passthru = { inherit runtimeDependencies qtDependencies pythonEnv; };

  meta = {
    description = "Material You desktop shell for Hyprland, built with Quickshell";
    homepage = "https://github.com/killmyselfrin/Velora";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "valora";
  };
}
