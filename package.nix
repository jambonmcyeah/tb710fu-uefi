# The firmware as a file with the header of a Linux kernel, so that everything
# that starts a kernel can start it. It is the same for every kind of computer
# that builds it.
{
  lib,
  stdenv,
  fetchCrate,
  fetchgit,
  llvmPackages_19,
  libuuid,
  python3,
  rustPlatform,
  applyPatches,
  callPackage,

  # Started instead if the firmware failed at the last start, for example U-Boot
  fallback ? null,
  # Shows the log on the screen
  showLog ? false,
  # The board package, the names of its platform, and its folder with the DXE core.
  # emulator/default.nix has other ones.
  board ? {
    pname = "tb710fu-uefi";
    platform = "tb710fuPkg/tb710fu.dsc";
    core = "tb710fuPkg/DxeCore";
    lockFile = ./Cargo.lock;
    packages = [ ./tb710fuPkg ];
  },
  # Features of the DXE core
  features ? lib.optional showLog "screen",
}:
let
  toolchain = callPackage ./rust.nix { };

  # Only the parts that are used, because all of it is large
  fetch =
    {
      repo,
      rev,
      hash,
      directories ? [ ],
    }:
    fetchgit {
      name = baseNameOf repo;
      url = "https://github.com/${repo}";
      inherit rev hash;
      fetchSubmodules = false;
      sparseCheckout = directories;
    };
  # As in the submodules of Mu-Silicium
  sources = {
    "." = fetch {
      repo = "Project-Silicium/Mu-Silicium";
      rev = "30cadfb43a8c2a234117a5503ca5b5c0058116c1";
      hash = "sha256-mm9dEcpT1HhqClAWlFJZkKdm/v2eD8CObERdTnrUNAU=";
      directories = [
        "Silicon/Qualcomm/LanaiPkg"
        "Silicon/Qualcomm/QcomPkg"
        "Silicon/Silicium/SiliciumNullPkg"
        "Silicon/Silicium/SiliciumPkg"
      ];
    };
    "Common/Mu" = fetch {
      repo = "microsoft/mu_plus";
      rev = "b85fb3793c7a7b1991ceff8257912825025866a9";
      hash = "sha256-YLrk7f8/HqEyFH5oydtKLE3mVTivxnCLh8eKBfDeCjA=";
      directories = [
        "MsCorePkg"
        "MsGraphicsPkg"
        "MsWheaPkg"
        "PcBdsPkg"
      ];
    };
    "Common/Mu_OEM_Sample" = fetch {
      repo = "microsoft/mu_oem_sample";
      rev = "8de23f4ae04866a0f4aa8d009f90d232c9bf42b6";
      hash = "sha256-dJwkJokmgSBzlOrCAXj+pZ5uZlghjPm1PhPCraipt1E=";
      directories = [ "OemPkg" ];
    };
    "Mu_Basecore" = fetch {
      repo = "microsoft/mu_basecore";
      rev = "c96049e1353260dadb7477a5ab70dec868db6c65";
      hash = "sha256-LUI+B9nYQ/0gL5PXgjni0BdXVkV5/dPSjnmS8oL26VI=";
      directories = [
        "ArmPkg"
        "ArmPlatformPkg"
        "BaseTools"
        "CryptoPkg"
        "EmbeddedPkg"
        "FatPkg"
        "MdeModulePkg"
        "MdePkg"
        "SecurityPkg"
        "UefiCpuPkg"
      ];
    };
    "Mu_Basecore/BaseTools/Source/C/BrotliCompress/brotli" = fetch {
      repo = "google/brotli";
      rev = "db24a98aed38a16de78cc05ca15cdd8dc2a0d92d";
      hash = "sha256-VxovP3xdRNeGotXe7R9vSoP6TWOjK3S0yaq4TF1wj6I=";
      directories = [ "c" ];
    };
    "Mu_Basecore/MdePkg/Library/BaseFdtLib/libfdt" = fetch {
      repo = "devicetree-org/pylibfdt";
      rev = "cfff805481bdea27f900c32698171286542b8d3c";
      hash = "sha256-BGEWqddR/iUTI+PufhYOswIU86VX9bEuMo4rjD2Zabw=";
      directories = [ "libfdt" ];
    };
  };

  crates = rustPlatform.importCargoLock {
    inherit (board) lockFile;
    allowBuiltinFetchGit = true;
  };
  patchCrate =
    pname: version: hash: patch:
    applyPatches {
      src = fetchCrate { inherit pname version hash; };
      patches = [ patch ];
    };
  patchedCrates = {
    arm-gic =
      patchCrate "arm-gic" "0.11.0" "sha256-HEL6u3aEh4DBc0FQ4TnuzSDLCnesc0peq/rR7yd1xbo="
        ./patches/arm-gic-redistributor-stride.patch;
    compile-time-macros =
      patchCrate "compile-time-macros" "0.4.0" "sha256-3ksF/MeZTktMjotHw6aUWjLP5sco4gPusUsAvbAWeBE="
        ./patches/compile-time-macros-source-date-epoch.patch;
    patina_dxe_core =
      patchCrate "patina_dxe_core" "25.0.0" "sha256-jLj5oRZaAx+du5cQ3A9yiJl+glKZGiVGcdXX9Rdb7FM="
        ./patches/patina_dxe_core-system-table.patch;
  };
  # For cargo --config
  cargoConfig = stdenv.mkDerivation {
    name = "tb710fu-uefi-cargo-config.toml";
    buildCommand = ''
      sed 's|"cargo-vendor-dir"|"${crates}"|' ${crates}/.cargo/config.toml > $out
      cat >> $out <<'EOF'
      [patch.crates-io]
      ${lib.concatStrings (lib.mapAttrsToList (name: path: "${name}.path = \"${path}\"\n") patchedCrates)}
      EOF
    '';
  };
in
stdenv.mkDerivation {
  inherit (board) pname;
  version = "0.1.0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions (
      [
        ./.cargo
        ./Cargo.lock
        ./Cargo.toml
      ]
      ++ board.packages
    );
  };

  nativeBuildInputs = [
    llvmPackages_19.clang-unwrapped
    llvmPackages_19.lld
    llvmPackages_19.llvm
    toolchain
    (python3.withPackages (p: [
      p.antlr4-python3-runtime
      p.distlib
      p.pyyaml
      p.regex
      p.setuptools
      p.toml
    ]))
  ];
  # For the tools that put the firmware together
  buildInputs = [ libuuid ];
  hardeningDisable = [ "all" ];
  # It has nothing to do with this computer
  allowedReferences = [ ];
  dontConfigure = true;
  dontFixup = true;
  enableParallelBuilding = true;

  buildPhase = ''
    runHook preBuild

    echo "The DXE core"
    export CARGO_HOME=$PWD/cargo
    (
      cd ${board.core}
      cargo build --locked --offline --release --config ${cargoConfig} -j "$NIX_BUILD_CORES" \
        --target aarch64-unknown-uefi --target-dir "$NIX_BUILD_TOP/target" \
        --features "${lib.concatStringsSep "," features}"
    )
    core=$(echo "$NIX_BUILD_TOP"/target/aarch64-unknown-uefi/release/*_dxe_core.efi)
    # The identifier of the file with the debug information, which is different each time
    python3 - "$core" <<'EOF'
    import re, sys
    data = open(sys.argv[1], "rb").read()
    data, count = re.subn(rb"RSDS.{8}LLD PDB\.", b"RSDS" + bytes(8) + b"LLD PDB.", data, flags=re.DOTALL)
    assert count == 1
    open(sys.argv[1], "wb").write(data)
    EOF

    mu=$NIX_BUILD_TOP/mu
    ${lib.concatStrings (
      lib.mapAttrsToList (path: source: ''
        mkdir -p "$mu/${path}"
        cp -r --no-preserve=ownership,timestamps ${source}/. "$mu/${path}"
        chmod -R u+w "$mu/${path}"
      '') sources
    )}
    patch -d "$mu" -p1 < ${./patches/pcd-dependency.patch}
    cp -r ${toString (map (path: lib.path.removePrefix ./. path) board.packages)} "$mu/"

    export WORKSPACE=$mu CONF_PATH=$mu/Conf EDK_TOOLS_PATH=$mu/Mu_Basecore/BaseTools
    export PACKAGES_PATH=$mu:$mu/Common/Mu:$mu/Common/Mu_OEM_Sample:$mu/Mu_Basecore:$mu/Silicon/Qualcomm:$mu/Silicon/Silicium
    # The order of sets ends up in the firmware
    export PYTHONHASHSEED=0
    export PYTHONPATH=$EDK_TOOLS_PATH/Source/Python PYTHON_COMMAND=python3 CLANG_BIN=
    patchShebangs "$EDK_TOOLS_PATH/BinWrappers/PosixLike" > /dev/null
    echo "The tools"
    make -s -j "$NIX_BUILD_CORES" -C "$EDK_TOOLS_PATH/Source/C" > tools.log 2>&1 || { tail -n 40 tools.log; exit 1; }
    export PATH=$EDK_TOOLS_PATH/Source/C/bin:$EDK_TOOLS_PATH/BinWrappers/PosixLike:$PATH
    mkdir -p "$CONF_PATH"
    for file in build_rule tools_def target; do
      cp "$EDK_TOOLS_PATH/Conf/$file.template" "$CONF_PATH/$file.txt"
    done

    echo "The firmware"
    base=0xA7100000
    size=0x300000
    (
      cd "$mu"
      python3 "$PYTHONPATH/build/build.py" -p ${board.platform} -a AARCH64 -t CLANGPDB -b DEBUG \
        -n "$NIX_BUILD_CORES" -D "DXE_CORE_BINARY=$core" \
        -D FD_BASE=$base -D FD_SIZE=$size -D FD_BLOCKS=0x300 -D MEMORY_PROTECTION=TRUE \
        -D SHIP_MODE=FALSE -D BUILDID_STRING=tb710fu
    ) > build.log 2>&1 || {
      grep -nE ': (fatal )?error:|lld-link: error|error [0-9A-F]{4}' build.log | head -n 40
      tail -n 20 build.log
      exit 1
    }

    # The second payload goes to 4 MiB, because it has to be aligned to 2 MiB
    clang --target=aarch64-none-elf ${lib.optionalString (fallback != null) "-DFALLBACK=0x400000"} \
      -c tb710fuPkg/BootShim/BootShim.S -o shim.o
    llvm-objcopy -O binary -j .text shim.o firmware.bin
    cat "$mu/Build/firmware/DEBUG_CLANGPDB/FV/SILICIUM_UEFI.fd" >> firmware.bin
    ${lib.optionalString (fallback != null) ''
      truncate -s 4M firmware.bin
      cat ${fallback} >> firmware.bin
    ''}

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm444 -t $out firmware.bin
    runHook postInstall
  '';

  passthru = { inherit cargoConfig toolchain; };

  meta = {
    description = "UEFI firmware for the Lenovo Xiaoxin Pad Pro GT (TB710FU)";
    homepage = "https://github.com/jambonmcyeah/tb710fu-uefi";
    license = lib.licenses.bsd2Patent;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
