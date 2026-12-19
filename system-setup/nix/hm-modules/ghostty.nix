{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.dotfiles.ghostty;

  # the Catppuccin themes repo for Ghostty
  catppuccin-ghostty = pkgs.fetchFromGitHub {
    owner = "catppuccin";
    repo = "ghostty";
    rev = "92b40c1137b647bdc21f999c098d19d3f59a0227";
    hash = "sha256-Heq2TMby/wFGt3pany9cQlnbvQD2+5qtnFxbZKpwkcI=";
  };

  # the actual Ghostty theme files
  themes-dir = "${catppuccin-ghostty}/themes/";
in
{
  options.dotfiles.ghostty = {
    enable = lib.mkEnableOption "Ghostty with dotfiles defaults";
    installPackage = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install the package via Nix (vs. just configure it)";
    };

    # For hosts that SSH sessions from Ghostty land on.
    # `ssh-terminfo` shell integration can't be fully relied on there because it installs
    # the terminfo once per user@host and caches that, so a rebuilt host is never set up again.
    terminfo = lib.mkEnableOption "Ghostty's terminfo in ~/.terminfo";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      home.packages = lib.mkIf cfg.installPackage (
        with pkgs;
        [
          ghostty
        ]
      );

      xdg.configFile = {
        "ghostty/themes".source = themes-dir;
        "ghostty/config".source = ../../../Applications/ghostty/config;
      }
      # Linux-specific options, pulled in inside the shared config via `config-file = ?linux.conf`
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        "ghostty/linux.conf".source = ../../../Applications/ghostty/linux.conf;
      };
    })

    # ~/.terminfo is on every ncurses' default search path; the Nix profile isn't on
    # non-NixOS hosts (`targets.genericLinux` only exports it to systemd user services).
    (lib.mkIf cfg.terminfo {
      home.file.".terminfo" = {
        source = "${pkgs.ghostty.terminfo}/share/terminfo";
        recursive = true;
      };
    })
  ];
}
