# The eye saver for one user: a user service in the graphical session, the
# eye-saver command, and the defaults for every setting that the user's
# settings file does not set.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.eye-saver;
  inherit (lib) mkOption types;

  setting =
    type: default: description:
    mkOption {
      inherit type default;
      description = "${description} The user's settings file overrides this value.";
    };

  defaultsFile = pkgs.writeText "eye-saver-defaults.json" (
    builtins.toJSON ({ version = 1; } // cfg.defaults)
  );
in
{
  options.services.eye-saver = {
    enable = lib.mkEnableOption "the eye saver, a break reminder with guided eye exercises";

    package = mkOption {
      type = types.package;
      default = pkgs.callPackage ../package.nix { };
      defaultText = lib.literalMD "the package of this flake";
      description = "The eye saver package.";
    };

    defaults = {
      enabled = setting types.bool true "Whether breaks are shown.";
      intervalMinutes = setting (types.ints.between 1 240) 20 "Minutes of work between two breaks.";
      breakSeconds =
        setting (types.ints.between 10 600) 70
          "Length of a break in seconds, shared between the exercises.";
      exercises = setting (types.nonEmptyListOf (
        types.enum [
          "gaze"
          "blink"
          "far"
        ]
      )) [ "gaze" "blink" "far" ] "The exercises of a break.";
      chime = setting types.bool true "Whether a sound plays when a break ends.";
      pauseDuringVideo =
        setting types.bool true
          "Whether a break waits while the focused window plays a video.";
      pauseDuringFullscreen =
        setting types.bool true
          "Whether a break waits while the focused window is full screen.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.allUnique cfg.defaults.exercises;
        message = "services.eye-saver.defaults.exercises must not name an exercise twice.";
      }
    ];

    home.packages = [ cfg.package ];

    systemd.user.services.eye-saver = {
      Unit = {
        Description = "Eye saver break reminder";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${lib.getExe cfg.package} run";
        Environment = [ "EYE_SAVER_DEFAULTS=${defaultsFile}" ];
        Restart = "on-failure";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
