## @file
#  Everything that does not depend on whether the firmware runs on the tablet
#
#  SPDX-License-Identifier: BSD-2-Clause-Patent
##

[Defines]
  SUPPORTED_ARCHITECTURES        = AARCH64
  BUILD_TARGETS                  = RELEASE|DEBUG
  SKUID_IDENTIFIER               = DEFAULT
  FLASH_DEFINITION               = tb710fuPkg/tb710fu.fdf
  USE_CUSTOM_DISPLAY_DRIVER      = 0
  SOC_TYPE                       = 3
  DEVICE_MODEL                   = 0
  ENABLE_SECUREBOOT              = 0
!ifndef $(TB710FU_RAM_GIB)
  DEFINE TB710FU_RAM_GIB         = 12
!endif

!include LanaiPkg/LanaiPkg.dsc.inc

[PcdsFixedAtBuild]
  # DDR
  gArmTokenSpaceGuid.PcdSystemMemoryBase|0x80000000

  gArmPlatformTokenSpaceGuid.PcdCPUCoresStackBase|0xA760D000
  gArmPlatformTokenSpaceGuid.PcdCPUCorePrimaryStackSize|0x40000

  gArmPlatformTokenSpaceGuid.PcdCoreCount|6

  # SMBIOS
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemManufacturer|"Lenovo"
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemRetailModel|"TB710FU"
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemModel|"Xiaoxin Pad Pro GT"
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemRetailSku|"TB710FU"
  gSiliciumPkgTokenSpaceGuid.PcdSmbiosSystemBoardModel|"TB710FU"

  gSiliciumPkgTokenSpaceGuid.PcdFrameBufferWidth|3200
  gSiliciumPkgTokenSpaceGuid.PcdFrameBufferHeight|2000
  gSiliciumPkgTokenSpaceGuid.PcdFrameBufferColorDepth|32

  gQcomPkgTokenSpaceGuid.PcdPlatformType|"LA"

  gEfiMdePkgTokenSpaceGuid.PcdDebugPrintErrorLevel|0x8000004E
  gEfiMdePkgTokenSpaceGuid.PcdDebugPropertyMask|0x2F

[LibraryClasses]
  # Describes the memory in the way that Patina needs
  MemoryInitPeiLib|tb710fuPkg/Library/MemoryInitPeiLib/MemoryInitPeiLib.inf
  SerialPortLib|tb710fuPkg/Library/RamoopsSerialPortLib/RamoopsSerialPortLib.inf

  DeviceBootManagerLib|tb710fuPkg/Library/DeviceBootManagerLib/DeviceBootManagerLib.inf
  # Without the calls into the firmware from before ABL, which only its drivers need
  PlatformPeiLib|SiliciumNullPkg/Library/PlatformPeiLibNull/PlatformPeiLibNull.inf
  ConfigurationMapLib|tb710fuPkg/Library/ConfigurationMapLib/ConfigurationMapLib.inf
  FdtLib|MdePkg/Library/BaseFdtLib/BaseFdtLib.inf

# Without this, they still write to the log when Linux calls them, which has not
# mapped its memory
[LibraryClasses.common.DXE_RUNTIME_DRIVER]
  DebugLib|MdePkg/Library/DxeRuntimeDebugLibSerialPort/DxeRuntimeDebugLibSerialPort.inf

[BuildOptions]
  *_CLANGPDB_*_CC_FLAGS = -Wno-unused-but-set-variable -DTB710FU_RAM_GIB=$(TB710FU_RAM_GIB)
