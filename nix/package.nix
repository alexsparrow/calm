# calm, built with Nix. `nix build`, `nix run`, or the overlay in flake.nix.
{
  lib,
  stdenv,
  rustPlatform,
  pkg-config,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  wayland,
  libxkbcommon,
  vulkan-loader,
  libGL,
  fontconfig,
  freetype,
  libx11,
  libxcb,
  libxcursor,
  libxrandr,
  libxi,
  sqlite,
}:

let
  cargo = lib.importTOML ../Cargo.toml;
  # gpui opens these at runtime (Vulkan, Wayland, X11) rather than linking them.
  runtimeLibs = [
    wayland
    libxkbcommon
    vulkan-loader
    libGL
    fontconfig
    freetype
    libx11
    libxcb
    libxcursor
    libxrandr
    libxi
  ];
in
rustPlatform.buildRustPackage {
  pname = cargo.package.name;
  version = cargo.package.version;

  # Just the sources: no build output, devenv state or editor files.
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../Cargo.toml
      ../Cargo.lock
      ../src
      ../assets
      ../patches
      ../tests
    ];
  };

  cargoLock.lockFile = ../Cargo.lock;

  nativeBuildInputs = [
    pkg-config
  ] ++ lib.optionals stdenv.hostPlatform.isDarwin [
    rustPlatform.bindgenHook
  ] ++ lib.optionals stdenv.hostPlatform.isLinux [
    makeWrapper
    copyDesktopItems
  ];
  # The SQLite crate links the system library when building under Nix.
  buildInputs = [ sqlite ] ++ lib.optionals stdenv.hostPlatform.isLinux runtimeLibs;

  # The tests need nothing outside the sandbox (fake Google, in-memory and temp-file stores).
  doCheck = true;

  # Named after the app_id set in main.rs, so compositors tie the window to this entry.
  desktopItems = lib.optionals stdenv.hostPlatform.isLinux [
    (makeDesktopItem {
      name = "calm";
      desktopName = "calm";
      genericName = "Calendar";
      comment = "A calendar viewer built on a grammar of time";
      exec = "calm";
      icon = "x-office-calendar";
      categories = [
        "Office"
        "Calendar"
      ];
      startupWMClass = "calm";
    })
  ];

  postInstall = lib.optionalString stdenv.hostPlatform.isDarwin ''
    app="$out/Applications/Calm.app/Contents"
    mkdir -p "$app/MacOS"
    mv "$out/bin/calm" "$app/MacOS/calm"
    ln -s ../Applications/Calm.app/Contents/MacOS/calm "$out/bin/calm"
    cat > "$app/Info.plist" <<'EOF'
    ${lib.generators.toPlist { escape = true; } {
      CFBundleName = "Calm";
      CFBundleIdentifier = "com.github.alexsparrow.calm";
      CFBundleExecutable = "calm";
      CFBundlePackageType = "APPL";
      CFBundleVersion = cargo.package.version;
      CFBundleShortVersionString = cargo.package.version;
    }}
    EOF
  '';

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    wrapProgram $out/bin/calm --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
  '';

  meta = {
    description = "A calendar viewer built on a grammar of time";
    mainProgram = "calm";
    platforms = lib.platforms.linux ++ [ "aarch64-darwin" ];
  };
}
