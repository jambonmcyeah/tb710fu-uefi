## @file
#  The firmware for the Lenovo Xiaoxin Pad Pro GT (TB710FU)
#
# SPDX-License-Identifier: BSD-2-Clause-Patent
##

[Defines]
  PLATFORM_NAME                  = tb710fu
  PLATFORM_GUID                  = 0B7F6D2C-0A3E-4C58-9C61-6B4E0B9A7D31
  PLATFORM_VERSION               = 1.1
  DSC_SPECIFICATION              = 0x00010005
  OUTPUT_DIRECTORY               = Build/tb710fuPkg
  SUPPORTED_ARCHITECTURES        = AARCH64
  BUILD_TARGETS                  = RELEASE|DEBUG
  SKUID_IDENTIFIER               = DEFAULT
  FLASH_DEFINITION               = tb710fuPkg/tb710fu.fdf
  USE_CUSTOM_DISPLAY_DRIVER      = 0
!ifndef $(TB710FU_QEMU)
  DEFINE TB710FU_QEMU            = 0
!endif
!ifndef $(TB710FU_RAM_GIB)
  DEFINE TB710FU_RAM_GIB         = 12
!endif
  SOC_TYPE                       = 3
  DEVICE_MODEL                   = 0
  ENABLE_SECUREBOOT              = 0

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

!if $(TB710FU_QEMU) == 1
  gArmTokenSpaceGuid.PcdMonitorConduitHvc|TRUE
!endif

[LibraryClasses]
  # Describes the memory in the way that Patina needs
  MemoryInitPeiLib|tb710fuPkg/Library/MemoryInitPeiLib/MemoryInitPeiLib.inf
  SerialPortLib|tb710fuPkg/Library/RamoopsSerialPortLib/RamoopsSerialPortLib.inf

  DeviceBootManagerLib|tb710fuPkg/Library/DeviceBootManagerLib/DeviceBootManagerLib.inf
  # Without the calls into the firmware from before ABL, which only its drivers need
  PlatformPeiLib|SiliciumNullPkg/Library/PlatformPeiLibNull/PlatformPeiLibNull.inf
  MemoryMapLib|tb710fuPkg/Library/MemoryMapLib/MemoryMapLib.inf
  ConfigurationMapLib|tb710fuPkg/Library/ConfigurationMapLib/ConfigurationMapLib.inf
  FdtLib|MdePkg/Library/BaseFdtLib/BaseFdtLib.inf

# Without this, they still write to the log when Linux calls them, which has not
# mapped its memory
[LibraryClasses.common.DXE_RUNTIME_DRIVER]
  DebugLib|MdePkg/Library/DxeRuntimeDebugLibSerialPort/DxeRuntimeDebugLibSerialPort.inf

[BuildOptions]
  tb710fuPkg/*_*_*_CC_FLAGS = -Wno-pointer-sign
  *_CLANGPDB_*_CC_FLAGS     = -Wno-unused-but-set-variable -DTB710FU_RAM_GIB=$(TB710FU_RAM_GIB) -DTB710FU_QEMU=$(TB710FU_QEMU)
