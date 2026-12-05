# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ config, pkgs, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
    ];

  # Enable experimental features
  nix.settings = {
    experimental-features = ["nix-command" "flakes"];    
    substituters = [ "https://cache.nixos-cuda.org" ];
    trusted-public-keys = [ "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=" ];
    auto-optimise-store = true;
  };
  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Use latest kernel.
  boot.kernelPackages = pkgs.linuxPackages;
  # The open NVIDIA module always uses GSP firmware, so
  # NVreg_EnableGpuFirmware=0 is meaningless here, and NVreg_UseDPY is not a
  # real module parameter (the kernel logs "unknown parameter ... ignored").
  boot.kernelParams = [ "nvidia.NVreg_RestrictProfilingToAdminUsers=0" ];

  networking.hostName = "nixos"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "Europe/Amsterdam";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_GB.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "nl_NL.UTF-8";
    LC_IDENTIFICATION = "nl_NL.UTF-8";
    LC_MEASUREMENT = "nl_NL.UTF-8";
    LC_MONETARY = "nl_NL.UTF-8";
    LC_NAME = "nl_NL.UTF-8";
    LC_NUMERIC = "nl_NL.UTF-8";
    LC_PAPER = "nl_NL.UTF-8";
    LC_TELEPHONE = "nl_NL.UTF-8";
    LC_TIME = "nl_NL.UTF-8";
  };

  # Enable the X11 windowing system.
  # You can disable this if you're only using the Wayland session.
  services.xserver.enable = true;

  # Enable the KDE Plasma Desktop Environment.
  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  services.desktopManager.plasma6.enable = true;

  # Only offer the Plasma Wayland session. The machine runs the GPU in
  # discrete mode, so KWin on Wayland is the only setup we support; hiding the
  # X11 session prevents accidentally logging into it. We keep
  # services.xserver.enable above because Xwayland and the xkb config use it.
  # plasma-workspace.sessions normally ships both share/xsessions/plasmax11
  # and share/wayland-sessions/plasma, so expose only the Wayland one.
  services.displayManager.sessionPackages = pkgs.lib.mkForce [
    (pkgs.runCommand "plasma-wayland-only" { } ''
      mkdir -p $out/share/wayland-sessions
      ln -s ${pkgs.kdePackages.plasma-workspace.sessions}/share/wayland-sessions/plasma.desktop \
        $out/share/wayland-sessions/plasma.desktop
    '' // { providedSessions = [ "plasma" ]; })
  ];

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Load nvidia driver
  services.xserver.videoDrivers = [ "nvidia" ];

  # GPU mode: the firmware/BIOS "Graphics Device" setting is set to
  # "Discrete Graphics", which routes every display (the internal panel and
  # the Arzopa) through the NVIDIA RTX 3070 and disables the AMD 680M. KWin
  # therefore only ever sees a single GPU: no cross-GPU frame copy, and no
  # KWIN_DRM_DEVICES / PRIME override is needed. (Forcing NVIDIA as primary
  # while still in hybrid mode caused a KWin login loop / black greeter.)

  hardware = {
  	# Enable graphics driver system
	graphics = {
	    enable = true;
            enable32Bit = true;
	};
	# Configure Nvidia-specific driver package
	nvidia = {
	    # Modesetting is required
            modesetting.enable = true;

	    # Power management: save/restore dGPU VRAM across suspend/resume so the
	    # external display on the 3070 comes back reliably.
	    powerManagement.enable = true;
	    powerManagement.finegrained = false;

	    open = true; # open-source kernel module (recommended for RTX 3060)
            nvidiaSettings = true;
	    package = config.boot.kernelPackages.nvidiaPackages.stable;

            # No PRIME: in discrete mode the NVIDIA GPU drives every display,
            # so there is no iGPU to offload from. Do not re-enable
            # prime.offload here.
	};

  };

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };

  # Prevent WirePlumber 0.5 from restoring a stale mute on game audio streams
  # (Dota 2, etc.) when a game recreates its stream after an alt-tab.
  # WirePlumber >= 0.5 ignores Lua configs (main.lua.d), so use the new SPA-JSON
  # "stream.rules" section instead (see wireplumber's node/state-stream.lua).
  # Matches both the media role and the app names Dota 2 exposes (native "dota2"
  # and the SDL fallback), since the restore key depends on which props exist.
  services.pipewire.wireplumber.extraConfig."51-no-mute-game" = {
    "stream.rules" = [
      {
        matches = [
          { "media.role" = "Game"; }
          { "application.name" = "dota2"; }
          { "application.name" = "SDL Application"; }
        ];
        actions = {
          "update-props" = {
            "state.restore-props" = "false";
          };
        };
      }
    ];
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.xserver.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users."hal9000" = {
    isNormalUser = true;
    description = "hal9000";
    shell = pkgs.fish;
    extraGroups = [ "networkmanager" "wheel" ];
    packages = with pkgs; [
    #  thunderbird
    ];
  };

  # Install firefox.
  programs.firefox.enable = true;
  # Install GameMode
  programs.gamemode.enable = true;

  # Let unpatched binaries (uv-managed Python, wheels) find a dynamic linker
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc.lib
      zlib
      openssl
      libffi
      glibc
    ];
  };

  # Put ~/.local/bin on PATH for uv-installed tools
  environment.localBinInPath = true;
  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
  ];

  programs.fish.enable = true;
  programs.steam.enable = true;

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "26.05"; # Did you read the comment?

}
