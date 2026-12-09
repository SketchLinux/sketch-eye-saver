{
  lib,
  stdenvNoCC,
  writeShellApplication,
  quickshell,
  pipewire,
  sound-theme-freedesktop,
}:
let
  shell = stdenvNoCC.mkDerivation {
    pname = "sketch-eye-saver-shell";
    version = "0.1.0";
    src = ./shell;
    installPhase = ''
      mkdir -p $out
      cp *.qml *.js $out/
    '';
  };
in
writeShellApplication {
  name = "eye-saver";
  # pw-play plays the chime. niri comes from the session: it is the compositor.
  runtimeInputs = [
    quickshell
    pipewire
  ];
  runtimeEnv = {
    EYE_SAVER_SHELL = shell;
    EYE_SAVER_DEFAULT_CHIME = "${sound-theme-freedesktop}/share/sounds/freedesktop/stereo/complete.oga";
  };
  text = builtins.readFile ./eye-saver.sh;
  derivationArgs.passthru = { inherit shell; };
  meta = {
    description = "Break reminder with guided eye exercises for niri";
    homepage = "https://github.com/SketchLinux/sketch-eye-saver";
    license = with lib.licenses; [
      mit
      asl20
    ];
    platforms = lib.platforms.linux;
    mainProgram = "eye-saver";
  };
}
