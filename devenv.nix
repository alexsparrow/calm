{ pkgs, lib, ... }:

let
  # Libraries gpui links against or dlopens at runtime on Linux.
  runtimeLibs = with pkgs; lib.optionals stdenv.hostPlatform.isLinux [
    wayland
    libxkbcommon
    vulkan-loader
    libGL
    fontconfig
    freetype
    xorg.libX11
    xorg.libxcb
    xorg.libXcursor
    xorg.libXrandr
    xorg.libXi
    xorg.xcbutil
  ];
in
{
  languages.rust = {
    enable = true;
    channel = "stable";
    components = [ "rustc" "cargo" "clippy" "rustfmt" "rust-analyzer" "rust-src" ];
  };

  packages = with pkgs; [
    pkg-config
    clang
    cmake
    openssl
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
    pkgs.rustPlatform.bindgenHook
  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    pkgs.mold
    pkgs.vulkan-tools
  ] ++ runtimeLibs;

  env = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
    LD_LIBRARY_PATH = lib.makeLibraryPath runtimeLibs;
  };
  languages.rust.rustflags = lib.mkIf pkgs.stdenv.hostPlatform.isLinux "-C link-arg=-fuse-ld=mold";
}
