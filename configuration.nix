{
  identity,
  pkgs,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ./disko-config.nix
    ./modules/usb-device-mode.nix
  ];

  nixpkgs = {
    overlays = import ./overlays/nixpkgs.nix;
    config = {
      allowUnfree = true;
      cudaSupport = true;
      cudaCapabilities = ["8.7"];
    };
  };

  nix = {
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };

    settings = {
      extra-experimental-features = ["nix-command" "flakes"];
      # the vendor kernel and firmware take hours to rebuild on the board
      keep-outputs = true;
      min-free = 20000000000;
    };
  };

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
      modesetting.enable = true;
    };

    graphics.enable = true;
  };

  jetson.usbDeviceMode.enable = true;

  networking = {
    hostName = "turing";
    networkmanager.enable = true;
  };

  services.openssh = {
    enable = true;
    ports = [963];
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  services.endlessh = {
    enable = true;
    port = 22;
    openFirewall = true;
  };

  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
  };

  services.tailscale = {
    enable = true;
    openFirewall = true;
    # strict reverse path filtering drops traffic arriving over an exit node
    useRoutingFeatures = "client";
  };

  time.timeZone = "America/New_York";

  i18n.defaultLocale = "en_US.UTF-8";

  users.mutableUsers = false;

  users.users = {
    luisnquin = {
      isNormalUser = true;
      extraGroups = ["wheel" "video"];
      shell = pkgs.zsh;
      # initialHashedPassword only applies at account creation, which left an
      # unknown hash unrecoverable without editing the kernel command line
      hashedPassword = "$6$vDbOlJcxVKfs.De7$4RFNFrzqAnrDZs.isCuEaU2Bs4aHuKi6V24N02omZgs7.EIGtntNyJTVK.OFrwFMdGVGPy15rtuC4Rr8wxtW9/";
      openssh.authorizedKeys.keys = identity.lib.ssh.authorizedKeys.turing;
    };
  };

  security.sudo = {
    enable = true;
    wheelNeedsPassword = true;

    configFile = ''
      Defaults 	insults
    '';
  };

  services.getty.autologinUser = "luisnquin";

  environment.systemPackages = [pkgs.efibootmgr];

  services.fstrim.enable = true;

  # the gpu driver defaults to performance, which pins the max clock while idle
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="devfreq", KERNEL=="17000000.gpu", ATTR{governor}="simple_ondemand"
  '';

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
