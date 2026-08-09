{pkgs, ...}: {
  imports = [
    ./hardware-configuration.nix
    ./disko-config.nix
    ./modules/usb-device-mode.nix
    ./modules/nixpkgs-fixes.nix
  ];

  nixpkgs.config = {
    allowUnfree = true;
    cudaSupport = true;
    # reduces build times, produces smaller closures, and provides the CUDA compiler more opportunities for optimization
    cudaCapabilities = ["8.7"];
  };

  # nixos-rebuild passes these itself, so the box takes --flake while plain nix
  # calls still fail
  nix.settings.extra-experimental-features = ["nix-command" "flakes"];

  boot.loader = {
    timeout = 5;
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
  };

  hardware = {
    nvidia-jetpack = {
      enable = true;
      som = "orin-nano";
      super = true;
      carrierBoard = "devkit";
      # orin defaults to jetpack 6 and its 5.15 kernel; 7 is l4t 39.2 on 6.8
      majorVersion = "7";
      firmware.autoUpdate = true;
      # without nvidia_drm nothing owns the display under drm, so the firmware
      # framebuffer goes dark once nvdisplay binds and stays that way until X
      modesetting.enable = true;
    };

    graphics.enable = true;
  };

  # keeps a console and an ip on the type-c port, since hdmi/dp carries no
  # linux console on orin
  jetson.usbDeviceMode.enable = true;

  networking = {
    hostName = "ori0n";
    networkmanager.enable = true;
  };

  # the installer iso carried sshd, the installed system did not, and orin has
  # no linux console on hdmi/dp
  services.openssh = {
    enable = true;
    # keeps the real daemon off the port every scanner tries first; endlessh
    # holds 22 below
    ports = [963];
    settings = {
      # the account password is a weak default committed to a public repo, so
      # it stays usable at the physical console and nowhere else
      PasswordAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # answers 22 with an endless banner, so scanners hang instead of finding the
  # port closed and moving on
  services.endlessh = {
    enable = true;
    port = 22;
    openFirewall = true;
  };

  # resolves ori0n.local, since a board on dhcp cannot report its own lease
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    publish = {
      enable = true;
      addresses = true;
    };
  };

  services.tailscale = {
    enable = true;
    # opens the udp port tailscaled picks, so peers connect directly instead of
    # falling back to a derp relay
    openFirewall = true;
    # loosens reverse path filtering, which strict mode drops when traffic
    # arrives over an exit node
    useRoutingFeatures = "client";
  };

  time.timeZone = "America/New_York";

  i18n.defaultLocale = "en_US.UTF-8";

  # the flake is the sole authority on credentials: /etc/shadow is rewritten on
  # every activation, so any install from this repo yields the same login and a
  # local passwd cannot silently diverge from it
  users.mutableUsers = false;

  users.users = {
    luisnquin = {
      isNormalUser = true;
      extraGroups = ["wheel" "video"];
      shell = pkgs.zsh;
      # hashedPassword is reasserted on each activation; initialHashedPassword
      # applies only when the account is first created, which is what made an
      # unknown hash unrecoverable without editing the kernel command line
      hashedPassword = "$6$vDbOlJcxVKfs.De7$4RFNFrzqAnrDZs.isCuEaU2Bs4aHuKi6V24N02omZgs7.EIGtntNyJTVK.OFrwFMdGVGPy15rtuC4Rr8wxtW9/";
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIXW6vsDRgI/AiOdGnQOTyiz1uLFL0o66u0Ahcw9VWyd luis@quinones.pro"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMNOYm8dmSXKjgaBQDWCnSvcsGyiJILX3Vwejmkm150+"
      ];
    };
  };

  environment.pathsToLink = ["/libexec"];

  services.xserver = {
    enable = true;
    desktopManager.xterm.enable = true;
    displayManager.lightdm.enable = true;

    windowManager.i3 = {
      enable = true;
      # without a config i3 starts i3-config-wizard, which waits for a keypress
      # and leaves the screen blank until it gets one; the board has no console
      # on hdmi to notice that from
      configFile = ./i3/config;
      extraPackages = with pkgs; [
        dmenu
        i3status
        i3lock
        i3blocks
      ];
    };

    xkb.layout = "latam";

    # dpms defaults to cutting the output after 10 idle minutes, which on a board
    # that is mostly headless is indistinguishable from the display being broken
    serverFlagsSection = ''
      Option "BlankTime" "0"
      Option "StandbyTime" "0"
      Option "SuspendTime" "0"
      Option "OffTime" "0"
    '';
  };

  services.displayManager = {
    autoLogin = {
      enable = true;
      user = "luisnquin";
    };
    defaultSession = "none+i3";
  };

  programs.i3lock.enable = true;

  security = {
    pam.services.i3lock.enable = true;
    sudo = {
      enable = true;
      wheelNeedsPassword = true;

      configFile = ''
        Defaults 	insults
      '';
    };
  };

  # greetd used to claim tty1 and displace this autologin, leaving a password
  # prompt as the only way in; lightdm sits on tty7, so tty1..6 stay passwordless
  services.getty.autologinUser = "luisnquin";

  environment = {
    systemPackages = [
      pkgs.xclip
      pkgs.alacritty
      # the uefi variable store lives in qspi and survives reinstalls, so stale
      # boot entries accumulate and the boot order needs fixing from userspace
      pkgs.efibootmgr
    ];
    shellAliases = {
      copy = "xclip -selection clipboard";
    };
  };

  services.fstrim.enable = true;

  shared = {
    aliases.enable = true;
    zsh.enable = true;
  };

  console.keyMap = "es";

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  system.stateVersion = "25.05"; # Did you read the comment?
}
