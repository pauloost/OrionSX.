package com.armsx2.config

import org.junit.Assert.assertEquals
import org.junit.Test

class DeviceProfilesTest {
    @Test
    fun redMagic10Pro_isDetectedFromVendorAndSoc() {
        val identity = DeviceProfiles.DeviceIdentity(
            manufacturer = "nubia",
            brand = "nubia",
            model = "REDMAGIC",
            device = "generic",
            product = "generic",
            socModel = "SM8750",
        )

        assertEquals(DeviceProfiles.Profile.RedMagic10Pro, DeviceProfiles.detect(identity))
    }

    @Test
    fun sameSocFromAnotherVendor_doesNotReceiveRedMagicProfile() {
        val identity = DeviceProfiles.DeviceIdentity(
            manufacturer = "Other",
            brand = "Other",
            model = "Flagship",
            device = "flagship",
            product = "flagship",
            socModel = "SM8750",
        )

        assertEquals(DeviceProfiles.Profile.Default, DeviceProfiles.detect(identity))
    }

    @Test
    fun redMagicProfile_changesOnlyConservativeDisplayDefaults() {
        val base = Settings()
        val result = DeviceProfiles.freshInstallDefaults(
            base = base,
            profile = DeviceProfiles.Profile.RedMagic10Pro,
        )

        assertEquals(2.0f, result.upscaleFloat)
        assertEquals(1, result.orientation)
        assertEquals("auto", result.renderer)
        assertEquals(2, result.vsyncQueueSize)
        assertEquals(base.eeCycleRate, result.eeCycleRate)
        assertEquals(base.eeCycleSkip, result.eeCycleSkip)
        assertEquals(base.enableWideScreenPatches, result.enableWideScreenPatches)
    }
}
