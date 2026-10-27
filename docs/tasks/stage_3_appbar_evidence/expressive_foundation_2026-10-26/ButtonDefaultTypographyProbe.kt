    @Test fun disposableCompareUnspecifiedButtonTypography() {
        for (night in listOf(false, true)) {
            val config = Configuration(context.resources.configuration).apply {
                uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                    if (night) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
            }
            val themed = ContextThemeWrapper(context.createConfigurationContext(config),
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            val reference = com.google.android.material.button.MaterialButton(themed, null,
                androidx.appcompat.R.attr.borderlessButtonStyle).apply { text = "Save" }
            val actual = NativelyMeasurementHost.makeConfiguredButton(context,
                NativelyMeasurementHost.ButtonConfiguration(title = "Save", brightness = if (night) 0 else 1))
            println("BUTTON_DEFAULT night=$night referenceWeight=${reference.typeface.weight} actualWeight=${actual.typeface.weight} referenceSize=${reference.textSize} actualSize=${actual.textSize} referenceLetterSpacing=${reference.letterSpacing} actualLetterSpacing=${actual.letterSpacing}")
        }
    }
