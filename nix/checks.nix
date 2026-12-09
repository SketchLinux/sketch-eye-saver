{
  self,
  pkgs,
  home-manager,
}:
let
  inherit (pkgs) lib;
  package = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
  python = pkgs.python3.withPackages (ps: [ ps.jsonschema ]);

  home = home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      self.homeManagerModules.default
      {
        home = {
          username = "test";
          homeDirectory = "/home/test";
          stateVersion = "25.11";
        };
        services.eye-saver = {
          enable = true;
          defaults.intervalMinutes = 30;
          defaults.exercises = [ "far" ];
        };
      }
    ];
  };
  unit = home.config.xdg.configFile."systemd/user/eye-saver.service".source;
in
{
  inherit package;

  # Quickshell finds the singletons by their pragma; qmllint needs a qmldir.
  # Quickshell creates its window types itself, and a value source on a
  # property with an initial value is correct, so those warnings are off.
  qmllint =
    pkgs.runCommand "eye-saver-qmllint"
      {
        nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ];
      }
      ''
        cp ${../shell}/* .
        printf 'module EyeSaver\nsingleton Session Session.qml\nsingleton Settings Settings.qml\n' > qmldir
        qmllint \
          -I ${pkgs.quickshell}/lib/qt-6/qml \
          -I ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
          --uncreatable-type disable \
          --duplicate-property-binding disable \
          *.qml 2>&1 | tee lint.txt
        if grep '^Warning' lint.txt | grep -v 'not declared as singleton in qmldir'; then
          exit 1
        fi
        touch $out
      '';

  # The example files against the schema, and the reminder's own parser
  # against the same files.
  settings =
    pkgs.runCommand "eye-saver-settings"
      {
        nativeBuildInputs = [
          python
          pkgs.nodejs
        ];
      }
      ''
        python3 ${../tests/validate-examples.py} ${../schema/eye-saver.schema.json} ${../tests/settings}
        node ${../tests/settings-format.js} ${../shell} ${../tests/settings}
        touch $out
      '';

  # The home module gives a service that runs the package with defaults that
  # match the schema.
  home-module =
    pkgs.runCommand "eye-saver-home-module"
      {
        nativeBuildInputs = [ python ];
      }
      ''
        grep -qF 'ExecStart=${lib.getExe package} run' ${unit}
        defaults=$(grep -o 'EYE_SAVER_DEFAULTS=[^" ]*' ${unit} | cut -d= -f2)
        grep -qF '"intervalMinutes":30' "$defaults"
        python3 ${../tests/validate-examples.py} ${../schema/eye-saver.schema.json} ${../tests/settings} "$defaults"
        touch $out
      '';
}
