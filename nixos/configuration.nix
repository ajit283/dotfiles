# ThinkPad T14s Gen 6 NixOS Configuration
# Optimized for Intel Lunar Lake (Core Ultra 5 228V)

{ config, pkgs, helix ? null, nixpkgs-unstable ? null, ... }:

let
  # Prefer codex from unstable to track the latest CLI, fall back to stable if missing.
  codexPkg = if nixpkgs-unstable != null
    then nixpkgs-unstable.legacyPackages.${pkgs.system}.codex
    else pkgs.codex;
in
{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
      # home-manager is imported via flake.nix instead
    ];

  # ===== Boot Configuration =====
  boot = {
    # Bootloader
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;

    # Use latest kernel for Lunar Lake support
    kernelPackages = pkgs.linuxPackages_latest;

    # Kernel modules
    kernelModules = [ "kvm-intel" ];

    # Kernel parameters for better performance
    kernelParams = [
      "intel_pstate=active"  # Use Intel P-state driver
    ];

    # LUKS configuration
    initrd.luks.devices."luks-41c50b75-09e4-4b32-8071-f9aae921a435".device = "/dev/disk/by-uuid/41c50b75-09e4-4b32-8071-f9aae921a435";
  };

  # ===== Security =====
  security.sudo.wheelNeedsPassword = false;
  security.polkit.enable = true;
  security.rtkit.enable = true;  # Required for PipeWire

  # ===== Networking =====
  networking = {
    hostName = "nixos";
    networkmanager.enable = true;

    # Enable firewall with reasonable defaults
    firewall = {
      enable = true;
      allowedTCPPortRanges = [
        { from = 1714; to = 1764; }  # KDE Connect
      ];
      allowedUDPPortRanges = [
        { from = 1714; to = 1764; }  # KDE Connect
      ];
    };
  };

  # Enable mDNS for local network discovery
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # ===== Localization =====
  time.timeZone = "Europe/London";
  i18n.defaultLocale = "de_DE.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "de_DE.UTF-8";
    LC_IDENTIFICATION = "de_DE.UTF-8";
    LC_MEASUREMENT = "de_DE.UTF-8";
    LC_MONETARY = "de_DE.UTF-8";
    LC_NAME = "de_DE.UTF-8";
    LC_NUMERIC = "de_DE.UTF-8";
    LC_PAPER = "de_DE.UTF-8";
    LC_TELEPHONE = "de_DE.UTF-8";
    LC_TIME = "de_DE.UTF-8";
  };

  # ===== Hardware Configuration =====
  hardware = {
    # Enable latest firmware
    enableRedistributableFirmware = true;

    # Enable uinput for keyboard remapping (Kanata)
    uinput.enable = true;

    # Graphics - Intel Arc Graphics 130V/140V
    graphics = {
      enable = true;
      enable32Bit = true;  # For 32-bit applications
      extraPackages = with pkgs; [
        intel-media-driver  # LIBVA_DRIVER_NAME=iHD
        intel-vaapi-driver  # LIBVA_DRIVER_NAME=i965 (older)
        libvdpau-va-gl
        intel-compute-runtime  # OpenCL
        vpl-gpu-rt  # Intel VPL GPU Runtime
      ];
    };

    # Bluetooth
    bluetooth = {
      enable = true;
      powerOnBoot = true;
      settings = {
        General = {
          Enable = "Source,Sink,Media,Socket";
          Experimental = true;
        };
      };
    };
  };

  # ===== Firmware Updates =====
  services.fwupd.enable = true;

  # ===== Graphics & Display =====
  services.xserver = {
    displayManager.lightdm.enable = false;
    enable = true;

    # Keyboard layout
    xkb = {
      layout = "us";
      variant = "";
      options = "ctrl:swapcaps";  # Swap Caps Lock and Ctrl
    };

    # Intel modesetting driver
    videoDrivers = [ "modesetting" ];
  };

  # ===== KDE Plasma =====
  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  services.displayManager.defaultSession = "plasma";
  services.desktopManager.plasma6.enable = true;

  # Touchpad support
  services.libinput = {
    enable = true;
    touchpad = {
      tapping = true;  # Tap to click
      naturalScrolling = true;  # Natural (reverse) scrolling
      accelProfile = "adaptive";  # Adaptive acceleration
      accelSpeed = "0.3";  # Slight acceleration
      disableWhileTyping = true;  # Disable touchpad while typing
      clickMethod = "clickfinger";  # Clickfinger method (1 finger = left, 2 = right, 3 = middle)
      horizontalScrolling = true;  # Enable horizontal scrolling
      middleEmulation = true;  # Emulate middle click
      scrollMethod = "twofinger";  # Two-finger scrolling
    };
  };

  # ===== Audio - PipeWire =====
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    jack.enable = true;
    wireplumber.enable = true;

    # Low latency configuration
    extraConfig.pipewire."92-low-latency" = {
      context.properties = {
        default.clock.rate = 48000;
        default.clock.quantum = 1024;
        default.clock.min-quantum = 512;
        default.clock.max-quantum = 2048;
      };
    };

    extraConfig.pipewire."93-quality" = {
      context.properties = {
        default.clock.allowed-rates = [ 44100 48000 ];
        resample.quality = 10;
      };
    };
  };

  # ===== Power Management - TLP =====
  services.power-profiles-daemon.enable = false;
  services.tlp = {
    enable = true;
    settings = {
      # Balanced profile
      CPU_SCALING_GOVERNOR_ON_AC = "performance";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";

      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";

      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 0;

      # Intel P-state HWP
      CPU_MIN_PERF_ON_AC = 0;
      CPU_MAX_PERF_ON_AC = 100;
      CPU_MIN_PERF_ON_BAT = 0;
      CPU_MAX_PERF_ON_BAT = 50;

      # Disable USB autosuspend for reliability
      USB_AUTOSUSPEND = 0;

      # ThinkPad battery conservation mode (if supported)
      # START_CHARGE_THRESH_BAT0 = 75;
      # STOP_CHARGE_THRESH_BAT0 = 80;
    };
  };

  # Thermal management
  services.thermald.enable = true;

  # ===== Fingerprint Reader =====
  services.fprintd = {
    enable = true;
    tod.enable = true;  # Touch OEM Drivers
    tod.driver = pkgs.libfprint-2-tod1-goodix;  # ThinkPads often use Goodix
  };

  # PAM configuration for fingerprint
  security.pam.services.login.fprintAuth = true;
  security.pam.services.sudo.fprintAuth = true;

  # ===== Virtualization =====
  virtualisation = {
    # Docker
    docker = {
      enable = true;
      rootless = {
        enable = true;
        setSocketVariable = true;
      };
    };

    # libvirt
    libvirtd = {
      enable = true;
      qemu = {
        package = pkgs.qemu_kvm;
        swtpm.enable = true;
      };
    };
  };

  programs.virt-manager.enable = true;

  # ===== Wayland / Compositors =====
  programs.niri.enable = true;
  programs.hyprland.enable = true;

  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-gnome
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-hyprland
    ];
    config = {
      common.default = "gtk";
      niri.default = "gnome";
      hyprland.default = "hyprland";
    };
  };

  xdg.mime.defaultApplications = {
    "x-scheme-handler/http" = "google-chrome.desktop";
    "x-scheme-handler/https" = "google-chrome.desktop";
    "text/html" = "google-chrome.desktop";
    "application/xhtml+xml" = "google-chrome.desktop";
    "application/x-extension-htm" = "google-chrome.desktop";
    "application/x-extension-html" = "google-chrome.desktop";
    "application/x-extension-shtml" = "google-chrome.desktop";
    "application/x-extension-xhtml" = "google-chrome.desktop";
    "application/x-extension-xht" = "google-chrome.desktop";
  };

  # Enable Wayland in Electron apps
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";  # Electron apps use Wayland
    MOZ_ENABLE_WAYLAND = "1";  # Firefox Wayland
    EDITOR = "hx";  # Use Helix as default editor
  };

  # ===== User Configuration =====
  users.users.ajit = {
    isNormalUser = true;
    description = "Ajit Mistry";
    extraGroups = [
      "networkmanager"
      "wheel"
      "video"
      "audio"
      "docker"
      "libvirtd"
      "input"
      "uinput"
    ];
    packages = with pkgs; [];
  };

  # ===== Nix Configuration =====
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
  };

  # ===== System Packages =====
  nixpkgs.config.allowUnfree = true;

  environment.systemPackages = with pkgs; [
    # Editors
    vim
    helix

    # Keyboard remapping
    kanata

    # CLI tools
    claude-code
    codexPkg
    atuin
    wget
    libqalculate

    # Browsers
    (google-chrome.override {
      commandLineArgs = [
        "--ozone-platform=wayland"
        "--enable-features=WaylandWindowDecorations"
        "--enable-features=WebRTCPipeWireCapturer"
      ];
    })
    firefox
    thunderbird
    spotify

    # Wayland tools
    foot
    wezterm
    fuzzel
    waybar
    mako
    swaylock
    swayidle
    swww
    grim
    slurp
    wl-clipboard
    spotify-player

    # System utilities
    brightnessctl
    playerctl
    pavucontrol
    bluetuith  # TUI Bluetooth manager
    easyeffects

    # Development tools
    git
    gcc
    gnumake
    pkg-config
    nodejs_22
    uv
    ripgrep
    fd
    btop

    # Hardware utilities
    pciutils
    usbutils
    lshw
    libinput

    # Network utilities
    networkmanagerapplet

    # Archive tools
    zip
    unzip
    p7zip
    unrar

    # Graphics tools
    vulkan-tools
    mesa-demos

    # GTK/Qt theming
    gnome-themes-extra
    adwaita-icon-theme
    qt5.qtwayland
    qt6.qtwayland

    # Other utilities
    xdg-utils
    file
    tree
    lazygit
    zathura
    openconnect
  ];

  # ===== Programs & Services =====
  programs.kdeconnect.enable = true;
  programs.git.enable = true;

  # DBus for desktop applications
  services.dbus.enable = true;

  # GeoClue for location services
  services.geoclue2.enable = true;

  # ===== Fonts =====
  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    liberation_ttf
    fira-code
    fira-code-symbols
  ];

  # ===== Home Manager Configuration =====
  home-manager.users.ajit = { pkgs, ... }: {
    home.stateVersion = "25.11";

    # Environment variables
    home.sessionVariables = {
      EDITOR = "hx";
    };

    # Enable user fontconfig for custom fonts
    fonts.fontconfig.enable = true;

    # GTK theme (Catppuccin dark)
    gtk = {
      enable = true;
      theme = {
        name = "Catppuccin-Mocha-Standard-Lavender-Dark";
        package = pkgs.catppuccin-gtk;
      };
      gtk3.extraConfig = {
        "gtk-application-prefer-dark-theme" = 1;
      };
      gtk4.extraConfig = {
        "gtk-application-prefer-dark-theme" = 1;
      };
    };

    # Bash configuration with Atuin
    programs.bash = {
      enable = true;
      enableCompletion = true;
      historyControl = [ "ignoredups" "ignorespace" ];
      shellOptions = [
        "histappend"
        "checkwinsize"
        "extglob"
        "globstar"
        "checkjobs"
      ];
      shellAliases = {
        rebuild = "sudo nixos-rebuild switch --flake /etc/nixos#nixos";
        rebuild-update = "cd /etc/nixos && nix flake update && sudo nixos-rebuild switch --flake .#nixos";
        editconfig = "sudoedit /etc/nixos/configuration.nix";
      };
    };

    # Atuin shell history
    programs.atuin = {
      enable = true;
      enableBashIntegration = true;
      flags = [ "--disable-up-arrow" ];
      settings = {
        auto_sync = false;
        sync_frequency = "0";
        search_mode = "fuzzy";
        filter_mode = "global";
        style = "compact";
        inline_height = 20;
        show_preview = true;
        enter_accept = true;
      };
    };

    # Zoxide directory jumper
    programs.zoxide = {
      enable = true;
      enableBashIntegration = true;
    };

    # Mako notification daemon configuration
    services.mako = {
      enable = true;

      settings = {
        # Timeout settings
        default-timeout = 10000;  # 10 seconds auto-dismiss
        ignore-timeout = false;
        max-visible = 3;
        sort = "-time";
        layer = "overlay";
        anchor = "top-right";

        # Styling
        width = 300;
        height = 100;
        margin = "10";
        padding = "10";
        border-size = 2;
        border-radius = 5;
        font = "Fira Code 11";
        background-color = "#1e1e2eee";
        text-color = "#cdd6f4";
        border-color = "#89b4fa";
      };

      extraConfig = ''
        [urgency=low]
        default-timeout=10000
        border-color=#6c7086

        [urgency=critical]
        default-timeout=0
        border-color=#f38ba8
        ignore-timeout=1

        # Ignore network manager notifications
        [desktop-entry=org.freedesktop.network-manager-applet]
        invisible=1
      '';
    };

    # Foot terminal with Catppuccin Mocha theme
    # Fuzzel launcher with Catppuccin Mocha theme
    programs.fuzzel = {
      enable = true;
      settings = {
        main = {
          font = "Fira Code:size=6";
          dpi-aware = "yes";
          icons-enabled = false;
          show-actions = false;
          layer = "overlay";
          width = 55;
          horizontal-pad = 10;
          vertical-pad = 6;
          inner-pad = 5;
          terminal = "foot";
          lines = 5;
        };

        colors = {
          background = "1e1e2eee";
          text = "cdd6f4ff";
          match = "89b4faff";
          selection = "414356ff";
          selection-text = "cdd6f4ff";
          selection-match = "89b4faff";
          border = "313244ff";
        };

        border = {
          width = 4;
          radius = 0;
        };
      };
    };

    # Zathura PDF viewer (dark mode recolor)
    programs.zathura = {
      enable = true;
      options = {
        recolor = "true";
        recolor-keephue = "true";
        recolor-darkcolor = "#cdd6f4";
        recolor-lightcolor = "#1e1e2e";
        statusbar-bg = "#1e1e2e";
        statusbar-fg = "#cdd6f4";
        inputbar-bg = "#1e1e2e";
        inputbar-fg = "#cdd6f4";
        notification-bg = "#1e1e2e";
        notification-fg = "#cdd6f4";
      };
    };

    # Helix editor with Catppuccin Mocha theme
    programs.helix = {
      enable = true;
      defaultEditor = true;

      # Use custom fork with auto-reload capability from flake
      package = if helix != null
        then helix.packages.x86_64-linux.helix
        else pkgs.helix;

      settings = {
        theme = "catppuccin_mocha";

        editor = {
          default-yank-register = "+";
          line-number = "relative";
          jump-label-alphabet = "asdfjkl;ghqweruioptyzxcvn,m.";
          auto-reload = true;

          cursor-shape = {
            insert = "bar";
            normal = "block";
            select = "underline";
          };

          statusline = {
            left = ["mode" "spinner" "version-control" "file-name"];
            right = ["diagnostics" "selections" "register" "position-percentage" "position" "file-encoding"];
          };

          soft-wrap = {
            enable = true;
          };

          file-picker = {
            hidden = false;
          };
        };

        keys = {
          normal = {
            P = [
              "open_below"
              "normal_mode"
              "open_below"
              "normal_mode"
              "move_line_up"
              "paste_after"
              "move_line_down"
            ];
            p = "paste_before";
            j = "goto_word";
            l = "symbol_picker";
            k = "buffer_picker";
            f = "file_picker";
            "C-r" = ":rl";
            "C-S-r" = ":rla";
            tab = "goto_last_accessed_file";
            backspace = "delete_char_backward";
            ret = ["open_below" "normal_mode"];
            "]" = {
              s = "@/<space>=(<space>|\n)<ret><left><A-up>";
            };
            "[" = {
              s = "@?<space>=(<space>|\n)<ret><left><A-up>";
            };
          };

          select = {
            j = "extend_to_word";
            l = "symbol_picker";
            k = "buffer_picker";
            "C-u" = ["scroll_up" "scroll_up" "scroll_up" "scroll_up" "scroll_up" "scroll_up" "scroll_up" "scroll_up"];
            "C-d" = ["scroll_down" "scroll_down" "scroll_down" "scroll_down" "scroll_down" "scroll_down" "scroll_down" "scroll_down"];
          };
        };
      };

      languages = {
        language = [
          {
            name = "python";
            language-servers = ["pyright"];
            auto-format = false;
          }
        ];
      };
    };

    programs.foot = {
      enable = true;
      settings = {
        main = {
          font = "Berkeley Mono:size=8";
          dpi-aware = "yes";
          pad = "10x10";
        };

        csd = {
          preferred = "none";
        };

        colors = {
          foreground = "cdd6f4";
          background = "1e1e2e";

          # Cursor
          cursor = "11111b f5e0dc";

          # Regular colors
          regular0 = "45475a";
          regular1 = "f38ba8";
          regular2 = "a6e3a1";
          regular3 = "f9e2af";
          regular4 = "89b4fa";
          regular5 = "f5c2e7";
          regular6 = "94e2d5";
          regular7 = "bac2de";

          # Bright colors
          bright0 = "585b70";
          bright1 = "f38ba8";
          bright2 = "a6e3a1";
          bright3 = "f9e2af";
          bright4 = "89b4fa";
          bright5 = "f5c2e7";
          bright6 = "94e2d5";
          bright7 = "a6adc8";

          # Extended colors
          "16" = "fab387";
          "17" = "f5e0dc";

          # UI elements
          selection-foreground = "cdd6f4";
          selection-background = "414356";
          search-box-no-match = "11111b f38ba8";
          search-box-match = "cdd6f4 313244";
          jump-labels = "11111b fab387";
          urls = "89b4fa";
        };
      };
    };

    programs.waybar = {
      enable = true;
      settings = {
        mainBar = {
          layer = "top";
          position = "top";
          height = 30;
          spacing = 4;

          modules-left = [ "niri/workspaces" ];
          modules-center = [ "clock" ];
          modules-right = [ "pulseaudio" "network" "battery" ];

          "niri/workspaces" = {
            format = "{name}";
          };

          clock = {
            format = "{:%H:%M %a %d %b}";
            tooltip-format = "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>";
          };

          battery = {
            states = {
              warning = 30;
              critical = 15;
            };
            format = "{icon} {capacity}%";
            format-charging = " {capacity}%";
            format-plugged = " {capacity}%";
            format-icons = ["" "" "" "" ""];
          };

          network = {
            format-wifi = " {signalStrength}%";
            format-ethernet = " eth";
            format-linked = " net";
            format-disconnected = " off";
            tooltip-format = "{ifname}: {essid} {ipaddr}/{cidr}";
          };

          pulseaudio = {
            format = "{icon} {volume}%";
            format-muted = " Muted";
            format-icons = {
              default = ["" "" ""];
            };
            on-click = "pavucontrol";
          };

        };
      };

      style = ''
        * {
          border: none;
          border-radius: 0;
          font-family: "Berkeley Mono", monospace;
          font-size: 15px;
          min-height: 0;
        }

        window#waybar {
          background-color: rgba(30, 30, 46, 0.95);
          color: #cdd6f4;
        }

        #workspaces button {
          padding: 0 10px;
          color: #cdd6f4;
          background-color: transparent;
        }

        #workspaces button.active {
          background-color: #313244;
          color: #cdd6f4;
        }

        #clock,
        #battery,
        #network,
        #pulseaudio,
        #tray {
          padding: 0 10px;
          margin: 0 2px;
        }

        #battery.charging {
          color: #a6e3a1;
        }

        #battery.warning:not(.charging) {
          color: #f9e2af;
        }

        #battery.critical:not(.charging) {
          color: #f38ba8;
          animation-name: blink;
          animation-duration: 0.5s;
          animation-timing-function: linear;
          animation-iteration-count: infinite;
          animation-direction: alternate;
        }

        @keyframes blink {
          to {
            color: #1e1e2e;
          }
        }

        #pulseaudio.muted {
          color: #6c7086;
        }
      '';
    };


    # Niri configuration
    home.file.".config/niri/config.kdl".source = ./niri-config.kdl;

    # EasyEffects output presets (drop JSON presets into /etc/nixos/easyeffects/output)
    home.file.".local/share/easyeffects/output" = {
      source = ./easyeffects/output;
      recursive = true;
    };


    # Kanata keyboard remapping configuration
    home.file.".config/kanata/config.kbd".text = ''
      ;; Kanata configuration for Space-layer arrows
      ;; Space tap = space, Space hold = arrow layer
      ;; Space tap = space, Space hold = arrow layer

      (defcfg
        process-unmapped-keys yes
      )

      (defsrc
        spc j k l scln
      )

      (deflayer base
        @spc j k l scln
      )

      (deflayer arrows
        _ left down up rght
      )

      (defalias
        ;; Space: tap for space, hold for arrows layer
        spc (tap-hold 200 200 spc (layer-toggle arrows))
      )
    '';

    # Kanata systemd service
    systemd.user.services.kanata = {
      Unit = {
        Description = "Kanata keyboard remapper";
        Documentation = "https://github.com/jtroo/kanata";
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.kanata}/bin/kanata -c %h/.config/kanata/config.kbd";
        Restart = "on-failure";
      };
      Install = {
        WantedBy = [ "default.target" ];
      };
    };
  };

  # ===== System State Version =====
  system.stateVersion = "25.11";
}
