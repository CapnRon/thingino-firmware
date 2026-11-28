# ZRT boot-chain image assembly (included from the top-level Makefile when
# BR2_THINGINO_BOOT_ZRT=y).
ZRT_TAG        := $(BINARIES_DIR)/zrt-tag.bin
ZRT_ROOTFS     := $(BINARIES_DIR)/rootfs.jzlzma
ZRT_BASE_IMAGE := $(call qstrip,$(BR2_PACKAGE_THINGINO_ZRT_BASE_IMAGE))
ZRT_KERNEL     := $(BINARIES_DIR)/uImage
ZRT_IMAGE      := $(BINARIES_DIR)/thingino-$(CAMERA).bin
ZRT_LZMA_TOOL  := $(call qstrip,$(BR2_PACKAGE_THINGINO_ZRT_LZMA_TOOL))

$(ZRT_ROOTFS): $(BINARIES_DIR)/rootfs.cpio
	INGENIC_LZMA_TOOL=$(ZRT_LZMA_TOOL) $(BR2_EXTERNAL_THINGINO_PATH)/scripts/zrt/pack_zrt_cpio.sh $< $@

$(ZRT_IMAGE): $(ZRT_BASE_IMAGE) $(ZRT_TAG) $(ZRT_KERNEL) $(ZRT_ROOTFS)
	$(BR2_EXTERNAL_THINGINO_PATH)/scripts/zrt/assemble_zrt_image.sh \
		$(ZRT_BASE_IMAGE) $(ZRT_TAG) $(ZRT_KERNEL) $(ZRT_ROOTFS) $@
