package com.armsx2.config

import android.os.Build

/**
 * Conservative first-install profiles for hardware we can identify reliably.
 *
 * A profile only changes settings that are both reversible and broadly safe.
 * Game-specific hacks, frame skipping, cycle underclocking and custom GPU
 * drivers are deliberately never enabled here.
 */
object DeviceProfiles {
    enum class Profile {
        Default,
        RedMagic10Pro,
    }

    data class DeviceIdentity(
        val manufacturer: String,
        val brand: String,
        val model: String,
        val device: String,
        val product: String,
        val socModel: String,
    )

    fun currentIdentity(): DeviceIdentity = DeviceIdentity(
        manufacturer = Build.MANUFACTURER.orEmpty(),
        brand = Build.BRAND.orEmpty(),
        model = Build.MODEL.orEmpty(),
        device = Build.DEVICE.orEmpty(),
        product = Build.PRODUCT.orEmpty(),
        socModel = if (Build.VERSION.SDK_INT >= 31) Build.SOC_MODEL.orEmpty() else "",
    )

    fun detect(identity: DeviceIdentity): Profile {
        val deviceText = listOf(
            identity.manufacturer,
            identity.brand,
            identity.model,
            identity.device,
            identity.product,
        ).joinToString(" ").lowercase()
        val soc = identity.socModel.lowercase()

        val isNubiaOrRedMagic =
            "redmagic" in deviceText ||
                "red magic" in deviceText ||
                "nubia" in deviceText
        val isTenPro =
            "redmagic 10 pro" in deviceText ||
                "red magic 10 pro" in deviceText ||
                "sm8750" in soc

        return if (isNubiaOrRedMagic && isTenPro) Profile.RedMagic10Pro else Profile.Default
    }

    fun freshInstallDefaults(
        base: Settings = Settings(),
        profile: Profile = detect(currentIdentity()),
    ): Settings = when (profile) {
        Profile.Default -> base
        Profile.RedMagic10Pro -> base.copy(
            // 2× is a conservative fit for the device's 2688×1216 panel. It is
            // noticeably cleaner than native PS2 output without forcing the
            // 3×/4× cost on difficult games.
            upscaleFloat = 2.0f,
            // PS2 games and the default touch layout are landscape-first.
            orientation = 1,
            // Keep renderer Auto: MainActivityRuntime already steers Auto to
            // Vulkan on Adreno, while retaining a safe fallback path.
            renderer = "auto",
            // Preserve the two-frame queue. Zero-frame mode reduces latency but
            // has less scheduling slack and caused frame-pacing regressions.
            vsyncQueueSize = 2,
        )
    }
}
